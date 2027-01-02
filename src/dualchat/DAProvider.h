#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

/* One AI module registration. state: 0=ready(landed) 1=waiting(user material) 2=planned */
@interface DAProvider : NSObject {
    NSString *_providerId; NSString *_name; NSString *_homeURL;
    NSString *_bridgeResource; NSString *_handlerName; NSInteger _state;
    CGFloat _r; CGFloat _g; CGFloat _b; BOOL _proxyHint; NSString *_note;
    NSString *_dataStoreId; /* 非空=独立持久化 WKWebsiteDataStore 标识(UUID 串),空=defaultDataStore */
}
@property (nonatomic, copy) NSString *providerId;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *homeURL;
@property (nonatomic, copy) NSString *bridgeResource; /* nil until landed */
@property (nonatomic, copy) NSString *handlerName;
@property (nonatomic, assign) NSInteger state;
@property (nonatomic, assign) CGFloat r; @property (nonatomic, assign) CGFloat g; @property (nonatomic, assign) CGFloat b;
@property (nonatomic, assign) BOOL proxyHint;
@property (nonatomic, copy) NSString *note;
@property (nonatomic, copy) NSString *dataStoreId;
@end

@interface DAProviderRegistry : NSObject
+ (NSArray *)allProviders; /* Muse, 豆包, DeepSeek, Kimi, Gemini, ChatGPT, 千问 */
/* AI茶话会 Muse 第二账号:同 muse.ai/桥 JS,独立持久化 dataStore
   隔离 cookie,不与单聊主账号共用登录态;providerId 独立使登录态
   落盘/桥状态表分开,handlerName 仍 daBridge_muse 与桥 JS 对齐。 */
+ (DAProvider *)groupMuseProvider;
/* AI茶话会多角色窗口:同一 Muse 账号开多个独立窗口,分别扮演
   除豆包外的成员(deepseek/kimi/gemini/chatgpt/qianwen/muse)。
   useGroupStore=YES 与第二账号共用独立 store,NO 用主账号 store;
   每角色 providerId 独立,登录落盘/桥状态分开,handler 同 muse。 */
+ (DAProvider *)roleMuseProviderForKey:(NSString *)key
                        useGroupStore:(BOOL)useGroupStore;
@end
