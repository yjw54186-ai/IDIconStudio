#import <UIKit/UIKit.h>
#import "DAProvider.h"
#import "DAWebBridge.h"
#import "DAMessageCell.h"

/* IDIconStudio 3.0:只保留消息表+聊天逻辑。顶栏/输入框/抽屉/状态行
   全部由宿主壳提供(左上角切换/头像状态气泡/快捷栏/+面板/输入框/
   左卡/右卡),经 DAHost.h C API 回写状态。玻璃/动画套宿主体系。 */
@interface DAChatViewController : UIViewController {
    DAProvider *_provider;
    DAWebBridge *_bridge;
    UITableView *_table; UIView *_loadingMask; UILabel *_loadingLab; BOOL _historyLoading; /* build215 只点历史加载时显弹窗,默认进入不加 */
    NSMutableArray *_messages; NSMutableArray *_pending;
    NSMutableSet *_expandedIds; NSMutableSet *_thinkCollapsed337; /* build337 生成中自动展开的手动收起覆盖 */
    double _genStart337; BOOL _webDirty337; /* build337 思考计时起点/网页展开期UI脏标记 */
    NSInteger _revealDispThinkLen337; NSUInteger _revealDispThinkHash337; NSInteger _revealThinkLen337; /* build337 disp缓存键含thinking */
    BOOL _generating;
    double _lastProgress443; BOOL _bridgeGen443; double _sendBase443; /* 桥进展心跳/生成态/本轮发送时刻(epoch) */
    NSString *_blockHint422; double _blockAt422; /* build422 最近阻断原因(验证码/登录/网络)供网页层看门狗分类 */
    BOOL _loggedInKnown; BOOL _loggedIn; double _loginEvidenceAt289; /* build289 */
    BOOL _nearBottom;
    NSInteger _lastScrapedCount;
    UIView *_spacer; UIView *_topFade332; id _pull332; BOOL _histLazy332; /* build332 下拉懒加载态:提交不重置窗 */ /* build332 下拉刷新懒加载历史 */ /* build332 顶部渐隐防气泡钻头像区 */
    UIView *_pullPill333; UILabel *_pullLab333; id _pullSpin333; BOOL _pullLoading333; BOOL _pullWait333; BOOL _pullEnding333; CGFloat _pullHold333; CGFloat _pullSettle333; NSInteger _pullState333; double _pullAt333; /* build333 自绘下拉:跟手胶囊/保持位移/等刮取回位 */
    UILabel *_histHint335; BOOL _histGate335; BOOL _histFresh335; NSString *_histAnchorSig335; NSInteger _histAnchorIdx335; NSInteger _histTail335; NSInteger _histAnchorLen335; NSInteger _histCount335; NSString *_histLastSig335; BOOL _pullDidExpand335; /* build335/336 门控范围:历史对话(左卡点开,六家)+不能删除主聊天的AI(Muse进页)默认不加载下拉才分批;其余进页自动加载。锚=当前轮次首条签名 */
    BOOL _unreadArm336; NSString *_unreadSeen336; NSString *_unreadCid336; NSString *_unreadCounted336; BOOL _pullGate336; NSInteger _pullModelBefore336; /* build336 未读只认真新回复(本轮发送武装/尾签名基线);下拉门控批显形与失效明示 */
    BOOL _vidBg333; /* build333 后台桥内video已被点开,关闭/交接时同步停+恢复刮取 */
    CGFloat _spacerH;
    CGFloat _topInset; CGFloat _bottomInset;
    BOOL _started;
    BOOL _loginAutoShown;
    BOOL _cloudAutoShown;
    BOOL _cloudOn;
    BOOL _thinkingOn; BOOL _webOn; BOOL _workOn;
    double _toggleCalibUntil460; NSMutableDictionary *_toggleDesired460;
    NSMutableDictionary *_toggleReplayAt460; /* 开关校准期望态/重放防循环 */
    id _synthesizer;
    CGRect _webFrame; BOOL _webShown; NSUInteger _webAnimGen; /* 网页版2.6原样:页内对角展开窗 */
    UIView *_webGlass; /* build223 浏览器展开页液态玻璃底板(网页窗下垫,四周露6pt玻璃边) */
    NSUInteger _sendSeq;
    NSInteger _aiIdx;
    UIView *_fbOverlay; UIView *_fbCard; UITextView *_fbText; UILabel *_fbPlaceholder;
    NSMutableArray *_fbChips; NSString *_fbCategory; NSInteger _fbIndex; /* build178 点踩反馈玻璃窗 */
    NSString *_lastSig; /* build178 刮取签名去重 */
    NSMutableArray *_sigRing331; NSMutableDictionary *_logSig331; /* build331 签名环/日志同签名只记变化 */
    double _compDedupAt331; CGFloat _compDedupOld331; CGFloat _compDedupNew331; CGFloat _compDedupDelta331; /* build331 补偿dedup实例变量(原static跨AI串) */
    BOOL _flightDestSet331; /* build331 飞行dest平滑/冻结 */
    NSInteger _lastRowCount; NSInteger _changedRow322; BOOL _forceFullReload; /* build322 流式只刷变化行 */ BOOL _entranceBusy; /* build179 入场不掉帧 */
    NSInteger _windowStart; BOOL _expandingWindow; /* build189 切对话只渲末15条,上滑扩窗 */
    NSInteger _lastWindow276; CGFloat _anchorSigW276; CGFloat _anchorSigBottom276; CGFloat _anchorSigTop276; CGFloat _anchorSigBounds276; NSInteger _anchorSigCount276; NSInteger _anchorSigWindow276; NSInteger _anchorSigReveal276; NSUInteger _anchorSigHash276; NSUInteger _anchorSigExpanded276; BOOL _anchorSigValid276; /* build276 DeepSeek架构优化:表格事务不变量+底锚签名缓存 */
    NSTimeInterval _switchGraceUntil; /* build200 切对话宽限:空刮取不覆盖旧消息 */
    UIView *_vidMask; UIView *_vidCard; id _vidPlayer; WKWebView *_vidWeb;
    NSString *_vidLink; NSString *_vidName; BOOL _vidPending; CGFloat _vidAspect; id _vidLayer; /* build211 视频控件弹窗 */
    NSString *_vidStream; BOOL _vidFull; BOOL _vidPlaying; BOOL _vidScrubbing;
    float _vidRate; double _vidCur; double _vidDur; /* build212 进度/暂停/倍速/全屏/下载 */
    id _vidSlider; UILabel *_vidTime; UIButton *_vidPlayBtn; UIButton *_vidRateBtn; UIButton *_vidFullBtn;
    NSArray *_closeWinMsgs; NSString *_closeWinCid; BOOL _closeWinGen; /* build206 关窗缓存到期回放 */
    double _kbAnimUntil245; /* build245 键盘动画期pinBottom不抢offset防闪跳 */
    NSUInteger _flightGen312; double _flightUntil312; NSUInteger _transSeq312; /* build312 发送飞行代次/窗口+补偿动画序号 */
    id _compLink326; CGFloat _compTy326; CGFloat _compVel326; CGFloat _compOmega326; CGFloat _compVMax326; double _compLast326; BOOL _compActive326; /* build326 单弹簧补偿:位移/速度/角频/速度预算,重定向保速度不重启段 */
    id _flightCell315; NSString *_flightMsgId315; /* build315 连发:在飞真卡+消息id,被新一轮顶替时先恢复显形不留隐形气泡 */
    NSString *_revealKey248; NSInteger _revealShown248; NSInteger _revealRow248; BOOL _revealActive248; DAMessage *_revealDisp248; NSInteger _revealDispShown248; /* build248 逐字追赶:全量预加载缓冲,显示层慢追 */
    NSMutableArray *_revealQueue250; NSMutableSet *_revealDone250; /* build250 收消息全存容器逐个释放 */
    NSArray *_buffered251; NSMutableArray *_attQueue251; BOOL _uiPending251; BOOL _attActive251; /* build251 单条流式队列:模型先提交/UI合并/附件串行 */
    double _lastMsgAt281; int _genWatch281; BOOL _genWatchArmed320; BOOL _musePollArmed320; BOOL _isCurrent323; id _claudePollTimer323; int _idleTicks482; /* build323 Muse常驻轮询 */ /* build320 看门狗防重置+原生主动轮询刮取 */ /* build281 Muse生成看门狗:无消息回调超时强刮/释放生成态 */
    NSString *_lastCid327; NSInteger _sendTry327; double _newConvVerifiedAt481; double _newSideChatVerifiedAt484; /* build327 Muse统一提交门/发送同步重试;484旁聊专用验证时刻 */
    id _flightLink328; UIView *_flightClone328; double _flightT0_328; CGFloat _flightSlim328; CGRect _flightDest328; NSUInteger _flightGen328; /* build328 气泡与粒子同轨迹逐帧飞行 */
    BOOL _clearLatch313; BOOL _clearFresh313; NSString *_clearCid313; NSArray *_clearBan313; NSInteger _clearBase313; /* build313 清除闩锁epoch:清除前旧消息永不复活 */
    NSMutableDictionary *_convCache; NSString *_switchCid;
    double _lastSubmitAt346; NSString *_lastSubmitSig346; /* build346 提交单路幂等:同签名0.45s内只发一次,真连发同文(重新输入)不受影响 */
    NSMutableDictionary *_convCacheAt346; NSMutableArray *_convCacheOrder346; /* build346 会话缓存LRU+过期 */
    BOOL _reloadQueued346; /* build346 reload单路防抖:scheduleReload/scheduleUI251共用一队 */ BOOL _reloadPending; BOOL _liveText233; BOOL _sendAnim233; BOOL _liveLatch238; NSInteger _liveFromRow238; NSInteger _themeGen241; BOOL _themeReload297; /* build297 主题只重配可见行 */ /* build233 本轮回复文字粒子/发送圆形动画 */ /* build232 reload节流不重置 */ /* build225 点对话列表先显内存缓存,刮取后刷新 */
}
- (id)initWithProvider:(DAProvider *)provider aiIdx:(NSInteger)aiIdx;
- (DAProvider *)provider;
- (NSInteger)aiIdx;
- (void)activate;          /* 挂网页(隐藏保活)+首次加载/刷新 */
- (void)deactivate;        /* 切走:保活不销毁,只停朗读 */
- (void)setHostTopInset:(CGFloat)top bottomInset:(CGFloat)bottom;
- (void)setHostTopInset:(CGFloat)top bottomInset:(CGFloat)bottom animDuration:(double)dur305; /* build305 气泡过渡同拍 */
- (BOOL)generating;
- (BOOL)loggedInKnown; - (BOOL)loggedIn;
- (UIScrollView *)hostScrollView;   /* 消息表:宿主三卡手势接线用 */
- (NSString *)currentTitle;
- (NSString *)latestAssistantText;
- (NSString *)latestAssistantAttachmentsJSON; /* build415 豆包等回复图片/视频附件回填网页层 */
- (NSString *)latestAssistantThinking; /* build422 最新助手思考(含思考-only条,增量上屏) */
- (NSString *)latestAssistantSearchInfo; /* build422 最新助手搜索状态 */
- (NSInteger)assistantTurnCount425; /* build425 助手条数(轮次证据:同文回复靠它认新轮) */
- (NSString *)latestAssistantSourcesJSON425; /* build425 最新助手搜索来源JSON */
- (NSString *)latestBlockHint; /* build422 120s内阻断原因,无则空 */
- (void)hostScrapeNow; /* build422 看门狗重刮(不切页不刷会话列表) */
- (NSInteger)hostRetryPending; /* build422 幂等重试:0无待发 1已发送证据 2已重发失败条 3在途 */
- (NSInteger)hostRetryPending443:(NSString *)turnId; /* 重发带网页 turnId,回执按 id 挂气泡 */
/* 生成进展出口(桥 lastProgressAt443/bridgeGenerating443 转发):
   长回复看门狗按「距上次进展」判,不按发送起总时长硬杀。
   hostProgressAge443 回秒数,-1=本轮发送后尚无进展证据(旧进展
   不冒充本轮);hostLastProgressAt443 为 epoch 秒,0=无。 */
- (double)hostProgressAge443;
- (double)hostLastProgressAt443;
- (BOOL)hostBridgeGenerating443;
/* 上次已知登录态(-1 从未确认/0 未登录/1 已登录)+确认时刻 epoch;
   当前态未知时供宿主展示「上次已知(时间)」,不得当当前态。 */
- (NSInteger)hostLastKnownLogin443;
- (double)hostLastKnownLoginAt443;
- (void)hostRefreshLogin474; /* 后台预热:探登录态,不切当前AI */
- (NSInteger)hostOnlineState474; /* -1未知 0离线 1在线 */
- (double)hostOnlineAt474; /* 在线态实证时刻 epoch 秒,0=无实证 */
- (NSString *)hostCurrentURL474; /* 当前网页完整地址,无页回空串 */
- (double)hostNewConvVerifiedAt481; /* 桥回读新对话已验证时刻,0=未验证 */
- (double)hostNewSideChatVerifiedAt484; /* build484 桥回读 /thread/new 空旁聊验证时刻,0=未验证 */
/* 定案发送失败队列(队列丢弃/附件超限/看门狗定案),宿主轮询取走
   后按 turnId 回网页气泡明示失败可重试;每项 {turnId,method,detail} */
- (NSArray *)hostTakeSendFailures443;
/* 宿主输入框驱动 */
- (void)hostSendText:(NSString *)text;
- (void)hostSendText:(NSString *)text files:(NSArray *)files; /* build300 文字可空,附件随发 */
- (void)hostSendText:(NSString *)text turnId:(NSString *)turnId;
- (void)hostSendText:(NSString *)text files:(NSArray *)files turnId:(NSString *)turnId;
- (void)hostStop;
- (void)hostOpenAttachment;      /* 网页文件输入(附件进网页) */
- (BOOL)hostThinkingOn; - (BOOL)hostWebOn; - (BOOL)hostWorkOn;
- (void)hostSetToggle:(NSString *)name on:(BOOL)on;
/* 网页层(登录/云电脑/blob) */
- (void)hostShowWebLayer;
- (void)hostHideWebLayer;
- (void)hostLayoutWebLayer:(CGRect)frame;
/* 左卡数据/动作 */
- (NSArray *)conversations;      /* DAConversation 数组 */
- (NSArray *)sideItems;          /* NSDictionary label/key 数组 */
- (void)hostRefreshLeft;
- (void)hostNewConversation;
- (void)hostNewSideChat484; /* build484 茶话会角色专用:直达 /thread/new,绝不导航首页主聊天 */
- (void)hostSwitchConversation:(NSString *)cid;
- (void)hostDeleteConversation:(NSString *)cid;
- (void)hostRenameConversation:(NSString *)cid title:(NSString *)title;
- (void)hostSearchConversations:(NSString *)keyword;
- (void)hostClickSideItem:(NSString *)key;
- (void)hostRenameCurrent:(NSString *)title;
- (void)hostClearLocal;          /* build313 清本地+网页开新对话+闩锁,不删账号对话 */
- (void)hostRefresh;             /* 重新刮取+会话列表 */
- (void)hostEvalJS:(NSString *)js completion:(void (^)(id, id))cb;
- (void)hostPlayBlob;
- (void)hostPlayVideoLink:(NSString *)link name:(NSString *)name; /* build433 网页抖音卡提取真流 */
- (void)hostPlayVideoLink:(NSString *)link name:(NSString *)name cover:(NSString *)cover;            /* 最近一条 blob 视频交网页层播放 */
- (void)hostSaveState;           /* 落盘钩子(状态由宿主保存) */
@end

@interface DACodeRunViewController : UIViewController {
    NSString *_html; WKWebView *_web; BOOL _loaded; UILabel *_errLab346; /* build346 运行失败明示 */
}
- (id)initWithHTML:(NSString *)html;
@end
