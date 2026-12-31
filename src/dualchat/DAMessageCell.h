#import <UIKit/UIKit.h>
#import "DAModels.h"
@class DAMessageCell;
@protocol DAMessageCellDelegate
- (BOOL)respondsToSelector:(SEL)aSelector;
@optional
- (BOOL)cellDidTapCopy:(DAMessageCell *)cell; /* build331 成功才flash */
- (void)cellDidTapRegenerate:(DAMessageCell *)cell;
- (void)cellDidTapLike:(DAMessageCell *)cell dislike:(BOOL)dislike;
- (void)cellDidTapEdit:(DAMessageCell *)cell;
- (void)cellDidTapRetry:(DAMessageCell *)cell;
- (void)cellDidToggleThinking:(DAMessageCell *)cell;
- (void)cellDidTapDownloadCode:(NSString *)code lang:(NSString *)lang;
- (void)cellDidTapRunCode:(NSString *)code lang:(NSString *)lang;
- (BOOL)cellDidTapSpeak:(DAMessageCell *)cell; /* build331 成功才flash */
- (void)cellDidTapAttachment:(DAMessageCell *)cell atIndex:(NSInteger)idx;
- (void)cellDidTapSource:(NSString *)url;
- (void)cellDidTapSources:(DAMessageCell *)cell; /* build182 N个网页胶囊 */
- (void)cellDidTapLink:(NSString *)url;
@end
/* 3.0 气泡重新设计:液态玻璃(宿主 applyGlassUnified 真 UIGlassEffect)+
   六 AI 主题色;思考折叠/引用来源逐个可点/附件逐个卡/Markdown 链接可点。
   动画沿用宿主令牌(玻璃按钮按压由系统玻璃承担)。 */
@interface DAMessageCell : UITableViewCell {
    DAMessage *_model; id<DAMessageCellDelegate> _delegate; BOOL _thinkingExpanded; BOOL _dark;
    UIColor *_accent;
    UIView *_card;            /* 玻璃气泡/卡容器 */
    UILabel *_bubble; UIButton *_thinkBtn; UIView *_thinkBox; UILabel *_thinkLabel;
    NSMutableArray *_segmentViews; NSMutableArray *_codeTexts; NSMutableArray *_codeLangs; NSMutableArray *_codeRunnable; NSArray *_segments;
    NSMutableArray *_sourceBtns; NSMutableArray *_attachBtns;
    UIView *_actions;
    NSString *_cfgKey; /* build175 配置缓存键:同内容不重建段/玻璃 */
    /* build187 布局测高缓存:layoutSubviews每帧被三卡滑动布局级联触发,
       旧实现逐段DAMarkdown render+测高+sizeThatFits=左右滑卡主因;
       同宽同内容只测一次,滑动只摆frame。 */
    CGFloat _layW; NSString *_layKey;
    NSMutableArray *_segHs; CGSize _bubbleSize; CGSize _thinkSize;
    CGSize _thinkGlassSize335; /* build335 思考玻璃上次应用/校验时的盒尺寸:高度<=29时宿主玻璃误判胶囊,layout终框须重申 */
    CGFloat _srcBtnW; NSMutableArray *_actWs; CGFloat _cardW242; /* build242 助手气泡贴字宽缓存 */
    BOOL _sendFlight238; BOOL _particlePending; /* build238 飞行中reload不抢alpha */ double _lastParticleAt; unsigned _particleSeed; /* build232 粒子汇聚成文字 */
    NSString *_particleMsgId; /* build233 粒子延后重试认消息,复用不串 */
    NSMutableArray *_particleSegIdx236; BOOL _particleThink236; /* build236 只对新变文字段采样字形粒子 */
    NSMutableArray *_particleClip241; BOOL _particleSameMsg241; double _particleActiveUntil241; NSInteger _themeGen241; /* build241 新增range/防reload抢alpha */
    NSInteger _renderedThemeGen287; BOOL _themeChanged287; /* build287 段复用重染判定 */
    UIButton *_copyBtn; UIButton *_speakBtn; UIButton *_runBtn; /* build196 底排三项 */ UIButton *_editBtn; UIButton *_retryBtn;
}
@property (nonatomic, retain) DAMessage *model;
@property (nonatomic, assign) id<DAMessageCellDelegate> delegate;
@property (nonatomic, assign) BOOL thinkingExpanded;
@property (nonatomic, assign) BOOL dark;
@property (nonatomic, assign) NSInteger themeGen241; /* build241 换主题重渲 */
- (void)configureWithModel:(DAMessage *)m expanded:(BOOL)exp dark:(BOOL)dark accent:(UIColor *)accent;
- (void)configureWithModel:(DAMessage *)m expanded:(BOOL)exp dark:(BOOL)dark accent:(UIColor *)accent liveText:(BOOL)live; /* build233 live=本轮发送的回复,文字粒子 */
- (void)finishSendFlight235;    /* build235 落位显真卡+粒子成字 */
+ (void)daParticleShift241:(double)dy; /* build241 键盘抬高同步overlay,粒子不被输入法顶错位 */
+ (void)daParticleReset245; /* build245 切/新对话清已播登记 */
- (void)playEntrance;
- (void)playEntranceWithDelay:(double)delay; /* build179 入场只transform+alpha,玻璃预渲染栅格化 */
+ (CGFloat)heightForModel:(DAMessage *)m width:(CGFloat)w expanded:(BOOL)exp;
@end
