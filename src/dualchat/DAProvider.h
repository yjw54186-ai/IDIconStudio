#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

/* One AI module registration. state: 0=ready(landed) 1=waiting(user material) 2=planned */
@interface DAProvider : NSObject {
    NSString *_providerId; NSString *_name; NSString *_homeURL;
    NSString *_bridgeResource; NSString *_handlerName; NSInteger _state;
    CGFloat _r; CGFloat _g; CGFloat _b; BOOL _proxyHint; NSString *_note;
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
@end

@interface DAProviderRegistry : NSObject
+ (NSArray *)allProviders; /* DeepSeek, Doubao, Muse, ChatGPT, Kimi, Gemini */
@end
