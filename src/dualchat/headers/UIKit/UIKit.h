/* Minimal UIKit declarations for Linux cross-compile. Enum values match real UIKit. */
#pragma clang diagnostic ignored "-Wprotocol"
#ifndef DA_UIKIT_H
#define DA_UIKIT_H
#import <Foundation/Foundation.h>
@class UIView, UIViewController, UIColor, UIFont, UILabel, UIButton, UIWindow, UIApplication, UIImage, UIScrollView, UITableView, UITextView, UITextField;
@class UIScreen, UIScene, UIWindowScene, UISceneSession, UISceneConnectionOptions, UISceneConfiguration;
typedef enum { NSTextAlignmentLeft=0, NSTextAlignmentCenter=1, NSTextAlignmentRight=2 } NSTextAlignment;
typedef enum { UIViewAutoresizingNone=0, UIViewAutoresizingFlexibleLeftMargin=1, UIViewAutoresizingFlexibleWidth=2, UIViewAutoresizingFlexibleRightMargin=4, UIViewAutoresizingFlexibleTopMargin=8, UIViewAutoresizingFlexibleHeight=16, UIViewAutoresizingFlexibleBottomMargin=32 } UIViewAutoresizing;
typedef enum { UIControlStateNormal=0, UIControlStateHighlighted=1, UIControlStateDisabled=2, UIControlStateSelected=4 } UIControlState;
typedef enum { UIControlEventTouchDown=1, UIControlEventTouchUpInside=64, UIControlEventValueChanged=4096, UIControlEventEditingChanged=131072 } UIControlEvents;
typedef enum { UIButtonTypeCustom=0, UIButtonTypeSystem=1 } UIButtonType;
typedef enum { UIControlContentHorizontalAlignmentCenter=0, UIControlContentHorizontalAlignmentLeft=1, UIControlContentHorizontalAlignmentRight=2 } UIControlContentHorizontalAlignment;
typedef enum { UITableViewStylePlain=0, UITableViewStyleGrouped=1 } UITableViewStyle;
typedef enum { UITableViewCellStyleDefault=0, UITableViewCellStyleValue1=1, UITableViewCellStyleValue2=2, UITableViewCellStyleSubtitle=3 } UITableViewCellStyle;
typedef enum { UITableViewCellSelectionStyleNone=0, UITableViewCellSelectionStyleBlue=1, UITableViewCellSelectionStyleGray=2, UITableViewCellSelectionStyleDefault=3 } UITableViewCellSelectionStyle;
typedef enum { UITableViewCellSeparatorStyleNone=0, UITableViewCellSeparatorStyleSingleLine=1 } UITableViewCellSeparatorStyle;
typedef enum { UITableViewCellAccessoryNone=0, UITableViewCellAccessoryDisclosureIndicator=1, UITableViewCellAccessoryDetailDisclosureButton=2, UITableViewCellAccessoryCheckmark=3 } UITableViewCellAccessoryType;
typedef enum { UITableViewScrollPositionNone=0, UITableViewScrollPositionTop=1, UITableViewScrollPositionMiddle=2, UITableViewScrollPositionBottom=3 } UITableViewScrollPosition;
typedef enum { UIBarButtonSystemItemDone=0, UIBarButtonSystemItemCancel=1, UIBarButtonSystemItemEdit=2, UIBarButtonSystemItemSave=3, UIBarButtonSystemItemAdd=4, UIBarButtonSystemItemTrash=16 } UIBarButtonSystemItem;
typedef enum { UIAlertControllerStyleActionSheet=0, UIAlertControllerStyleAlert=1 } UIAlertControllerStyle;
typedef enum { UIAlertActionStyleDefault=0, UIAlertActionStyleCancel=1, UIAlertActionStyleDestructive=2 } UIAlertActionStyle;
typedef enum { UIDocumentPickerModeImport=0, UIDocumentPickerModeOpen=1 } UIDocumentPickerMode;
typedef enum { NSStringDrawingUsesLineFragmentOrigin=1, NSStringDrawingUsesFontLeading=2 } NSStringDrawingOptions;
#define UITableViewAutomaticDimension (-1.0)
extern NSString * const UIKeyboardWillShowNotification;
extern NSString * const UIKeyboardWillHideNotification;
extern NSString * const UIKeyboardFrameEndUserInfoKey;
extern NSString * const UIKeyboardAnimationDurationUserInfoKey;

@interface CALayer : NSObject
- (void)setCornerRadius:(CGFloat)r;
- (void)setMasksToBounds:(BOOL)b;
- (void)setBorderWidth:(CGFloat)w;
- (void)setBorderColor:(CGColorRef)c;
- (void)setShadowColor:(CGColorRef)c;
- (void)setShadowOpacity:(float)o;
- (void)setShadowRadius:(CGFloat)r;
- (void)setShadowOffset:(CGSize)s;
- (void)setShouldRasterize:(BOOL)b;
- (void)setRasterizationScale:(CGFloat)s;
- (void)setAnchorPoint:(CGPoint)p;
@end
@interface CATransaction : NSObject
+ (void)begin; + (void)commit; + (void)setDisableActions:(BOOL)b;
@end
@interface UIResponder : NSObject
- (BOOL)becomeFirstResponder;
- (BOOL)resignFirstResponder;
- (BOOL)isFirstResponder;
- (void)setInputAccessoryView:(UIView *)v; /* build314 表单条压制真签名 */
- (id)inputAssistantItem; /* build314 */
@end
@interface NSObject (DAAssistant314)
- (void)setLeadingBarButtonGroups:(NSArray *)g;
- (void)setTrailingBarButtonGroups:(NSArray *)g;
@end
@protocol UISceneDelegate;
@protocol UIWindowSceneDelegate;
@interface UIScene : UIResponder
- (UISceneSession *)session;
@end
@interface UIWindowScene : UIScene
- (UIScreen *)screen;
@end
@interface UISceneSession : NSObject
- (NSString *)role;
@end
@interface UISceneConnectionOptions : NSObject
@end
@interface UISceneConfiguration : NSObject
+ (id)configurationWithName:(NSString *)name sessionRole:(NSString *)role;
- (void)setDelegateClass:(Class)cls;
- (Class)delegateClass;
@end
@protocol UIApplicationDelegate;
@interface UIApplication : UIResponder
+ (id)sharedApplication;
- (id)delegate;
- (void)setDelegate:(id)d;
- (BOOL)openURL:(NSURL *)url;
@end
int UIApplicationMain(int argc, char *argv[], NSString *principal, NSString *delegate);
@interface UIColor : NSObject
+ (id)secondaryLabelColor; + (id)labelColor;
+ (id)whiteColor; + (id)blackColor; + (id)clearColor; + (id)grayColor; + (id)lightGrayColor; + (id)redColor; + (id)blueColor;
+ (id)colorWithRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a;
- (CGColorRef)CGColor;
@end
@interface UIFont : NSObject
+ (id)systemFontOfSize:(CGFloat)s;
+ (id)systemFontOfSize:(CGFloat)s weight:(CGFloat)w;
+ (id)boldSystemFontOfSize:(CGFloat)s;
+ (id)italicSystemFontOfSize:(CGFloat)s;
+ (id)fontWithName:(NSString *)n size:(CGFloat)s;
@end
@interface UIImage : NSObject
+ (id)imageNamed:(NSString *)n;
+ (id)imageWithContentsOfFile:(NSString *)p;
@end
@interface UIScreen : NSObject
+ (id)mainScreen;
- (CGRect)bounds;
- (CGFloat)scale;
@end
@interface UIGestureRecognizer : NSObject
- (id)initWithTarget:(id)t action:(SEL)a;
- (UIView *)view;
- (CGPoint)locationInView:(UIView *)v;
- (NSInteger)state;
@end
@interface UITapGestureRecognizer : UIGestureRecognizer
@end
@interface UILongPressGestureRecognizer : UIGestureRecognizer
- (void)setMinimumPressDuration:(NSTimeInterval)d;
@end
@interface UIView : UIResponder
- (id)initWithFrame:(CGRect)f;
- (CGRect)frame; - (void)setFrame:(CGRect)f;
- (CGRect)bounds; - (void)setBounds:(CGRect)b;
- (CGPoint)center; - (void)setCenter:(CGPoint)c;
- (void)addSubview:(UIView *)v;
- (void)removeFromSuperview;
- (UIView *)superview;
- (NSArray *)subviews;
- (void)setBackgroundColor:(UIColor *)c;
- (void)setTintColor:(UIColor *)c;
- (UIColor *)backgroundColor;
- (void)setHidden:(BOOL)h; - (BOOL)isHidden;
- (void)setAlpha:(CGFloat)a; - (CGFloat)alpha;
- (void)setOpaque:(BOOL)o;
- (void)setUserInteractionEnabled:(BOOL)e;
- (void)setAutoresizingMask:(UIViewAutoresizing)m;
- (void)setClipsToBounds:(BOOL)c;
- (void)setTag:(NSInteger)t; - (NSInteger)tag;
- (CALayer *)layer;
- (void)setNeedsLayout;
- (void)layoutIfNeeded;
- (void)layoutSubviews;
- (CGSize)sizeThatFits:(CGSize)s;
- (void)addGestureRecognizer:(UIGestureRecognizer *)g;
- (void)bringSubviewToFront:(UIView *)v;
- (void)sendSubviewToBack:(UIView *)v;
- (void)endEditing:(BOOL)force;
- (UIEdgeInsets)safeAreaInsets;
+ (void)animateWithDuration:(NSTimeInterval)d animations:(void (^)(void))animations;
+ (void)animateWithDuration:(NSTimeInterval)d animations:(void (^)(void))animations completion:(void (^)(BOOL finished))completion;
+ (void)animateWithDuration:(NSTimeInterval)d delay:(NSTimeInterval)delay options:(NSUInteger)o animations:(void (^)(void))animations completion:(void (^)(BOOL finished))completion;
@end
@interface UIWindow : UIView
- (id)initWithWindowScene:(UIWindowScene *)scene;
- (void)setRootViewController:(UIViewController *)vc;
- (UIViewController *)rootViewController;
- (void)makeKeyAndVisible;
@end
@interface UILabel : UIView
- (void)setText:(NSString *)t; - (NSString *)text;
- (void)setAttributedText:(NSAttributedString *)t; - (NSAttributedString *)attributedText;
- (void)setFont:(UIFont *)f; - (UIFont *)font;
- (void)setTextColor:(UIColor *)c;
- (void)setNumberOfLines:(NSInteger)n;
- (void)setTextAlignment:(NSTextAlignment)a;
- (void)setLineBreakMode:(NSInteger)m;
- (void)setAdjustsFontSizeToFitWidth:(BOOL)b; /* build246 */
- (void)setMinimumScaleFactor:(CGFloat)f; /* build246 */
@end
@interface UIControl : UIView
- (void)addTarget:(id)t action:(SEL)a forControlEvents:(UIControlEvents)e;
- (void)setEnabled:(BOOL)e; - (BOOL)isEnabled;
- (void)setSelected:(BOOL)s; - (BOOL)isSelected;
@end
@interface UIButton : UIControl
+ (id)buttonWithType:(UIButtonType)t;
- (void)setTitle:(NSString *)t forState:(UIControlState)s;
- (NSString *)titleForState:(UIControlState)s;
- (void)setTitleColor:(UIColor *)c forState:(UIControlState)s;
- (UILabel *)titleLabel;
- (void)setContentHorizontalAlignment:(UIControlContentHorizontalAlignment)a;
- (void)setImage:(UIImage *)i forState:(UIControlState)s;
@end
@interface UIImageView : UIView
- (void)setImage:(UIImage *)i;
- (void)setContentMode:(NSInteger)m;
@end
@interface UIScrollView : UIView
- (CGPoint)contentOffset; - (void)setContentOffset:(CGPoint)o;
- (void)setContentOffset:(CGPoint)o animated:(BOOL)a;
- (CGSize)contentSize; - (void)setContentSize:(CGSize)s;
- (void)setBounces:(BOOL)b; - (void)setScrollEnabled:(BOOL)e;
- (void)setShowsHorizontalScrollIndicator:(BOOL)s;
- (void)setShowsVerticalScrollIndicator:(BOOL)s;
- (void)setDelegate:(id)d; - (id)delegate;
- (void)setKeyboardDismissMode:(NSInteger)m;
- (void)setContentInsetAdjustmentBehavior:(NSInteger)b;
- (UIEdgeInsets)contentInset; - (void)setContentInset:(UIEdgeInsets)i;
- (void)setScrollIndicatorInsets:(UIEdgeInsets)i;
- (BOOL)isDragging; - (BOOL)isTracking; - (BOOL)isDecelerating;
@end
@protocol UIScrollViewDelegate;
@interface UITableViewCell : UIView
- (id)initWithStyle:(UITableViewCellStyle)s reuseIdentifier:(NSString *)r;
- (UIView *)contentView;
- (UILabel *)textLabel;
- (UILabel *)detailTextLabel;
- (void)setSelectionStyle:(UITableViewCellSelectionStyle)s;
- (void)setSelectedBackgroundView:(UIView *)v; /* build246 */
- (void)setAccessoryType:(UITableViewCellAccessoryType)t;
- (NSString *)reuseIdentifier;
- (void)prepareForReuse;
@end
@protocol UITableViewDataSource;
@protocol UITableViewDelegate;
@interface UITableView : UIScrollView
- (id)initWithFrame:(CGRect)f style:(UITableViewStyle)s;
- (void)setDataSource:(id)d;
- (void)registerClass:(Class)c forCellReuseIdentifier:(NSString *)r;
- (id)dequeueReusableCellWithIdentifier:(NSString *)r;
- (id)dequeueReusableCellWithIdentifier:(NSString *)r forIndexPath:(NSIndexPath *)ip;
- (void)reloadData;
- (NSInteger)numberOfRowsInSection:(NSInteger)s; /* build276 真签名防寄存器错位 */
- (void)reloadRowsAtIndexPaths:(NSArray *)ips withRowAnimation:(NSInteger)a;
- (void)insertRowsAtIndexPaths:(NSArray *)ips withRowAnimation:(NSInteger)a;
- (NSArray *)visibleCells;
- (id)cellForRowAtIndexPath:(NSIndexPath *)ip;
- (void)setSeparatorStyle:(UITableViewCellSeparatorStyle)s;
- (void)setRowHeight:(CGFloat)h;
- (void)setEstimatedRowHeight:(CGFloat)h;
- (void)scrollToRowAtIndexPath:(NSIndexPath *)ip atScrollPosition:(UITableViewScrollPosition)p animated:(BOOL)a;
- (NSIndexPath *)indexPathForCell:(UITableViewCell *)c;
- (void)deselectRowAtIndexPath:(NSIndexPath *)ip animated:(BOOL)a;
- (void)beginUpdates; - (void)endUpdates;
- (UIView *)tableHeaderView; - (void)setTableHeaderView:(UIView *)v;
@end
@protocol UITextViewDelegate;
@interface UITextView : UIScrollView
- (void)setText:(NSString *)t; - (NSString *)text;
- (void)setFont:(UIFont *)f;
- (void)setTextColor:(UIColor *)c;
- (void)setEditable:(BOOL)e;
- (void)setSelectable:(BOOL)s;
- (void)setScrollEnabled:(BOOL)s;
- (void)setTextContainerInset:(UIEdgeInsets)i;
- (void)setAttributedText:(NSAttributedString *)t;
- (id)textContainer;
@end
@interface NSTextContainer : NSObject
- (void)setLineFragmentPadding:(CGFloat)v;
@end
@protocol UITextFieldDelegate;
@interface UITextField : UIControl
- (void)setText:(NSString *)t; - (NSString *)text;
- (void)setPlaceholder:(NSString *)p;
- (void)setFont:(UIFont *)f;
- (void)setDelegate:(id)d;
- (void)setBorderStyle:(NSInteger)s;
- (void)setClearButtonMode:(NSInteger)m;
- (void)setBackgroundColor:(UIColor *)c;
@end
@interface UIActivityIndicatorView : UIView
- (id)initWithActivityIndicatorStyle:(NSInteger)s;
- (void)startAnimating; - (void)stopAnimating;
- (void)setHidesWhenStopped:(BOOL)h;
@end
@interface UIBarButtonItem : NSObject
- (id)initWithCustomView:(UIView *)v;
- (id)initWithBarButtonSystemItem:(UIBarButtonSystemItem)i target:(id)t action:(SEL)a;
- (id)initWithTitle:(NSString *)t style:(NSInteger)s target:(id)tg action:(SEL)a;
@end
@interface UINavigationItem : NSObject
- (void)setLeftBarButtonItem:(UIBarButtonItem *)i;
- (void)setRightBarButtonItem:(UIBarButtonItem *)i;
- (void)setTitleView:(UIView *)v;
@end
@interface UIViewController : UIResponder
- (UIView *)view;
- (void)setView:(UIView *)v;
- (void)viewDidLoad;
- (void)viewWillAppear:(BOOL)a;
- (void)viewDidAppear:(BOOL)a;
- (void)viewWillDisappear:(BOOL)a;
- (void)viewDidLayoutSubviews;
- (void)setTitle:(NSString *)t; - (NSString *)title;
- (UINavigationItem *)navigationItem;
- (id)navigationController;
- (void)presentViewController:(UIViewController *)vc animated:(BOOL)a completion:(void (^)(void))c;
- (void)dismissViewControllerAnimated:(BOOL)a completion:(void (^)(void))c;
- (void)addChildViewController:(UIViewController *)vc;
- (void)removeFromParentViewController;
- (void)didMoveToParentViewController:(UIViewController *)vc;
- (void)willMoveToParentViewController:(UIViewController *)vc;
- (UIViewController *)parentViewController;
@end
@interface UIActivityViewController : UIViewController
- (id)initWithActivityItems:(NSArray *)items applicationActivities:(NSArray *)acts;
@end
@interface UINavigationController : UIViewController
- (id)initWithRootViewController:(UIViewController *)vc;
- (void)pushViewController:(UIViewController *)vc animated:(BOOL)a;
- (UIViewController *)popViewControllerAnimated:(BOOL)a;
- (void)setNavigationBarHidden:(BOOL)h animated:(BOOL)a;
@end
@interface UIAlertAction : NSObject
+ (id)actionWithTitle:(NSString *)t style:(UIAlertActionStyle)s handler:(void (^)(UIAlertAction *action))h;
@end
@interface UIAlertController : UIViewController
+ (id)alertControllerWithTitle:(NSString *)t message:(NSString *)m preferredStyle:(UIAlertControllerStyle)s;
- (void)addAction:(UIAlertAction *)a;
- (void)addTextFieldWithConfigurationHandler:(void (^)(UITextField *tf))h;
- (NSArray *)textFields;
@end
@protocol UIDocumentPickerDelegate;
@interface UIDocumentPickerViewController : UIViewController
- (id)initWithDocumentTypes:(NSArray *)types inMode:(UIDocumentPickerMode)mode;
- (void)setDelegate:(id)d;
- (void)setAllowsMultipleSelection:(BOOL)a;
@end
@interface UIPasteboard : NSObject
+ (id)generalPasteboard;
- (void)setString:(NSString *)s;
- (NSString *)string;
@end
@interface UISlider : UIControl /* build422 桩头补:__has_include(<UIKit/UIKit.h>)被桩头自身触发,本地守卫声明永不生效致本地编不过 */
- (void)setMinimumValue:(float)v; - (void)setMaximumValue:(float)v;
- (void)setValue:(float)v; - (float)value;
- (void)setMinimumTrackTintColor:(UIColor *)c; - (void)setMaximumTrackTintColor:(UIColor *)c;
- (void)setThumbTintColor:(UIColor *)c;
@end
@interface UIBezierPath : NSObject
+ (id)bezierPathWithRoundedRect:(CGRect)r cornerRadius:(CGFloat)cr;
- (void *)CGPath;
@end
void UIGraphicsBeginImageContextWithOptions(CGSize size, BOOL opaque, CGFloat scale);
UIImage *UIGraphicsGetImageFromCurrentImageContext(void);
void UIGraphicsEndImageContext(void);
#endif
