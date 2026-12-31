/* IDIconStudio 云编译版 Network Hub 入口挂载(临时方案)。
 *
 * 背景:任务约束不改 src/modules 现有代码,而占位面板
 * (19-networkhub.inc.m 的 vpnBuildInto)没有可点击入口。本文件在云编译版
 * 里给占位面板的 hero 区(标题 "Network Hub" 的卡片)叠一个透明按钮,
 * 点击打开 Swift 面板 IDNetworkHubBridge.present。
 * 待允许改 modules 时,删掉本文件、在 vpnBuildInto 里加一行
 * [NSClassFromString(@"IDNetworkHubBridge") performSelector:@selector(present)]
 * 即可。本地 Linux 包不含本文件,行为不变。
 *
 * MRC:主 target CLANG_ENABLE_OBJC_ARC=NO,与 dualchat 一致。 */
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static IMP g_origDidMoveToWindow = NULL;
static const NSInteger kIDHubButtonTag = 987001;

@interface IDHubEntry : NSObject
@end

@implementation IDHubEntry

+ (void)load {
    /* 灵动岛点按只回前台停留原页面,不自动进播放器:不再挂回前台监听。 */
    /* build418 修复启动闪退:UILabel 未重写 didMoveToWindow,
     * class_getInstanceMethod 拿到的是 UIView 的方法,直接
     * method_setImplementation 会把所有 UIView 的 didMoveToWindow
     * 换成本实现,非 UILabel 视图访问 .text 立刻崩溃(启动即崩)。
     * 必须用 class_addMethod 只给 UILabel 加覆盖方法。 */
    Class labelClass = [UILabel class];
    Method original = class_getInstanceMethod(labelClass, @selector(didMoveToWindow));
    if (!original) return;
    g_origDidMoveToWindow = method_getImplementation(original);
    Method replacement = class_getInstanceMethod(self, @selector(idhub_didMoveToWindow));
    if (!replacement) return;
    BOOL added = class_addMethod(labelClass, @selector(didMoveToWindow),
                                 method_getImplementation(replacement),
                                 method_getTypeEncoding(original));
    if (!added) {
        /* class_addMethod 失败只说明 UILabel 自己已有 didMoveToWindow,
         * 此时 original 就是 UILabel 自己的 Method(不是 UIView 的),
         * 直接换它的 IMP 安全;旧逻辑要求 own != original 永远不成立,
         * 这种情况下入口按钮永远挂不上。 */
        method_setImplementation(original, method_getImplementation(replacement));
    }
}

/* 被装到 UILabel 上的实现:self 是 UILabel。 */
- (void)idhub_didMoveToWindow {
    if (g_origDidMoveToWindow) {
        ((void (*)(id, SEL))g_origDidMoveToWindow)(self, @selector(didMoveToWindow));
    }
    if (![self isKindOfClass:[UILabel class]]) return;
    UILabel *label = (UILabel *)self;
    if (!label.window || ![label.text isEqualToString:@"Network Hub"]) return;
    UIView *hero = label.superview;
    UIView *card = hero.superview;
    if (!hero || !card) return;
    if ([card viewWithTag:kIDHubButtonTag]) return;

    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.tag = kIDHubButtonTag;
    button.frame = hero.frame;
    button.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    button.backgroundColor = [UIColor clearColor];
    button.accessibilityLabel = @"打开 Network Hub 面板";
    [button setTitle:@"打开 ›" forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold];
    button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentRight;
    button.contentEdgeInsets = UIEdgeInsetsMake(0, 0, 56, 16);
    [button addTarget:[IDHubEntry class]
               action:@selector(idhub_openPanel)
     forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:button];
    [card bringSubviewToFront:button];
}

+ (void)idhub_openPanel {
    Class bridge = NSClassFromString(@"IDNetworkHubBridge");
    if ([bridge respondsToSelector:@selector(present)]) {
        [bridge performSelector:@selector(present)];
    }
}

@end
