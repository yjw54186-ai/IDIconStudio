#import <Foundation/Foundation.h>

@interface DASource : NSObject { NSString *_title; NSString *_url; NSString *_site; NSString *_date; NSString *_snippet; NSString *_icon; }
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *url;
@property (nonatomic, copy) NSString *site;    /* build182 站点名 */
@property (nonatomic, copy) NSString *date;    /* build182 日期 */
@property (nonatomic, copy) NSString *snippet; /* build182 摘要 */
@property (nonatomic, copy) NSString *icon;    /* build182 站点图标URL */
@end

@interface DAMessage : NSObject {
    NSString *_role; NSString *_content; NSString *_thinking;
    NSArray *_sources; NSArray *_attachments; NSString *_messageId; NSString *_searchInfo;
    BOOL _pending; BOOL _sendFailed; BOOL _liked; BOOL _disliked;
    BOOL _sendAcked; /* build331 桥回执确认(与同文刮回同为发送证据) */
    NSString *_providerId; NSString *_conversationId; /* build331 mono键隔离 */
    NSInteger _baseline; /* scraped-message count when sent; -1 = unknown */
    NSInteger _fullLen322; /* build322 reveal截断显示时全量正文长,宽度预判锁上限 */
    NSInteger _thinkSecs337; /* build337 思考计时秒数(生成中走秒/完成定格,0=不显) */
}
@property (nonatomic, copy) NSString *role;
@property (nonatomic, copy) NSString *content;
@property (nonatomic, copy) NSString *thinking;
@property (nonatomic, retain) NSArray *sources;
@property (nonatomic, retain) NSArray *attachments;
@property (nonatomic, copy) NSString *messageId;
@property (nonatomic, copy) NSString *searchInfo; /* e.g. 搜索到 4 个网页 */
@property (nonatomic, assign) BOOL pending;   /* local echo not yet seen in web scrape */
@property (nonatomic, assign) BOOL sendFailed; /* send unverified: bubble shows retry */
@property (nonatomic, assign) BOOL liked;
@property (nonatomic, assign) BOOL disliked;
@property (nonatomic, assign) NSInteger baseline;
@property (nonatomic, assign) NSInteger fullLen322; /* build322 */
@property (nonatomic, assign) NSInteger thinkSecs337; /* build337 */
@property (nonatomic, assign) BOOL sendAcked; /* build331 */
@property (nonatomic, copy) NSString *providerId; /* build331 */
@property (nonatomic, copy) NSString *conversationId; /* build331 */
- (id)initWithDictionary:(NSDictionary *)dict index:(NSInteger)index;
@end

@interface DAConversation : NSObject { NSString *_convId; NSString *_title; BOOL _active; NSString *_group; }
@property (nonatomic, copy) NSString *convId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, assign) BOOL active;
@property (nonatomic, copy) NSString *group; /* build422 侧栏时间分组(今天/昨天/…)桥刮取,无则空 */
- (id)initWithDictionary:(NSDictionary *)dict index:(NSInteger)index;
@end

/* Merge rule (fixes local-bubble duplicate/vanish/reorder):
   scraped list is truth in web (DOM) order. A pending local user message is
   dropped only when a scraped user message with same normalized text appears
   at/after its send baseline (scraped count when sent), matched in send order
   so identical texts in different turns each consume one scrape and a history
   twin never swallows a new send. An unmatched pending (web user bubble not
   scraped, e.g. DeepSeek mobile selectors miss) is INSERTED at its baseline
   position -- before the assistant reply that arrived after it -- never
   appended after all scraped assistants. That append was the 1.1.5 bug:
   replies grouped on top, user bubbles below. Unknown baseline (-1) inserts
   before the trailing assistant run. Turns interleave U1 A1 U2 A2. */
@interface DAMessageMerger : NSObject
+ (NSArray *)mergeScraped:(NSArray *)scraped pending:(NSMutableArray *)pending;
+ (NSString *)normalize:(NSString *)s;
@end
