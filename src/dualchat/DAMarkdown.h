#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
@interface DAMarkdown : NSObject
+ (NSAttributedString *)render:(NSString *)md baseSize:(CGFloat)size dark:(BOOL)dark;
+ (void)setThemeColor241:(UIColor *)color gen:(NSInteger)gen; /* build241 气泡文字跟主题 */
+ (CGFloat)heightFor:(NSAttributedString *)s width:(CGFloat)w;
/* Split markdown into ordered segments: {type:text|code, lang, text}.
   Fenced code (```lang ... ```, longer fences, unclosed streaming fence)
   becomes one code segment; everything else stays text. */
+ (NSArray *)segmentsFor:(NSString *)md;
@end
