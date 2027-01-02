#import "DAProvider.h"

@implementation DAProvider
@synthesize providerId=_providerId, name=_name, homeURL=_homeURL, bridgeResource=_bridgeResource,
            handlerName=_handlerName, state=_state, r=_r, g=_g, b=_b, proxyHint=_proxyHint, note=_note,
            dataStoreId=_dataStoreId;
- (void)dealloc {
    [_providerId release]; [_name release]; [_homeURL release]; [_bridgeResource release];
    [_handlerName release]; [_note release]; [_dataStoreId release]; [super dealloc];
}
@end

static DAProvider *mk(NSString *pid, NSString *name, NSString *url, NSString *bridge,
                      NSInteger state, CGFloat r, CGFloat g, CGFloat b, BOOL proxy, NSString *note) {
    DAProvider *p = [[DAProvider alloc] init];
    p.providerId = pid; p.name = name; p.homeURL = url; p.bridgeResource = bridge;
    p.handlerName = [NSString stringWithFormat:@"daBridge_%@", pid];
    p.state = state; p.r = r; p.g = g; p.b = b; p.proxyHint = proxy; p.note = note;
    return [p autorelease];
}

@implementation DAProviderRegistry
+ (NSArray *)allProviders {
    static NSArray *all = nil;
    if (!all) {
        all = [[NSArray alloc] initWithObjects:
            /* 顺序与宿主 kMxAssistants 一致:Muse/豆包/DeepSeek/Kimi/Gemini/ChatGPT/千问(build435 第7家追加末位,旧下标不动) */
            mk(@"muse", @"Muse" /* build325 providerId小写:旧大写Muse致_isMuse318恒NO+handler daBridge_Muse与桥daBridge_muse对不上,post永不到原生 */, @"https://muse.ai/", @"bridge-claude", 0,
               0.16, 0.42, 0.95, YES, @"已接入：数据来自 muse.ai 网页版，可能需代理"),
            mk(@"doubao", @"豆包", @"https://www.doubao.com/chat/", @"bridge-doubao", 0,
               0.13, 0.62, 0.55, NO, @"已接入：数据来自 doubao.com 网页版，云电脑开启时切网页层接管"),
            mk(@"deepseek", @"DeepSeek", @"https://chat.deepseek.com/", @"bridge-deepseek", 0,
               0.30, 0.36, 0.92, NO, @"已接入：数据来自 chat.deepseek.com 网页版"),
            mk(@"kimi", @"Kimi", @"https://www.kimi.com/", @"bridge-kimi", 0,
               0.55, 0.35, 0.90, NO, @"已接入：数据来自 kimi.com 网页版，手机号/邮箱登录"),
            mk(@"gemini", @"Gemini", @"https://gemini.google.com/app", @"bridge-gemini", 0,
               0.20, 0.45, 0.95, YES, @"已接入：数据来自 gemini.google.com 网页版，可能需代理；Google 登录可能被网页版拦截"),
            mk(@"chatgpt", @"ChatGPT", @"https://chatgpt.com/", @"bridge-chatgpt", 0,
               0.05, 0.55, 0.48, YES, @"已接入：数据来自 chatgpt.com 网页版，可能需代理；Google 登录被拦时改邮箱密码"),
            mk(@"qianwen", @"千问", @"https://www.qianwen.com/", @"bridge-qianwen", 0,
               0.42, 0.30, 0.95, NO, @"已接入：数据来自 qianwen.com 网页版，手机号/扫码登录"),
            nil];
    }
    return all;
}
+ (DAProvider *)groupMuseProvider {
    static DAProvider *group = nil;
    if (!group) {
        group = [mk(@"muse-group", @"Muse", @"https://muse.ai/",
                    @"bridge-claude", 0, 0.16, 0.42, 0.95, YES,
                    @"AI茶话会第二账号：独立登录态，与单聊主账号互不影响") retain];
        group.handlerName = @"daBridge_muse"; /* 桥 JS 写死此名,同主账号桥 */
        /* 固定 UUID:同一独立持久化 store 跨重启复用,第二账号
           cookie 保留;与 defaultDataStore(主账号)完全隔离。 */
        group.dataStoreId = @"7A3E1C42-9B5D-4E8F-A6C1-2D4F8B0E5A97";
    }
    return group;
}
+ (DAProvider *)roleMuseProviderForKey:(NSString *)key
                        useGroupStore:(BOOL)useGroupStore {
    static NSMutableDictionary *roles = nil;
    if (!roles) roles = [[NSMutableDictionary alloc] init];
    NSString *cacheKey = [NSString stringWithFormat:@"%@|%d",
        key ?: @"muse", useGroupStore ? 1 : 0];
    DAProvider *p = [roles objectForKey:cacheKey];
    if (!p) {
        p = [mk([NSString stringWithFormat:@"muse-role-%@", key ?: @"muse"],
                @"Muse", @"https://muse.ai/", @"bridge-claude", 0,
                0.16, 0.42, 0.95, YES,
                @"AI茶话会多角色窗口:同一 Muse 账号独立窗口扮演群成员") retain];
        p.handlerName = @"daBridge_muse";
        if (useGroupStore)
            p.dataStoreId = @"7A3E1C42-9B5D-4E8F-A6C1-2D4F8B0E5A97";
        [roles setObject:p forKey:cacheKey];
    }
    return p;
}
@end
