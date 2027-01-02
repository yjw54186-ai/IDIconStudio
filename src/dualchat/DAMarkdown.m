#import "DAMarkdown.h"
#if __has_include(<objc/message.h>)
#import <objc/message.h> /* build417 真SDK用官方声明,防冲突 */
#else
extern id objc_msgSend(id, SEL);
#endif

/* Small Markdown renderer: headings, bold/italic/inline-code/link, lists,
   blockquote, fenced code, tables (monospace rows), hr. */
@implementation DAMarkdown
/* build189 渲染缓存共用:测高/布局/建cell三处同文只渲一次 */
+ (NSMutableDictionary *)daRenderCache {
    static NSMutableDictionary *c = nil;
    if (!c) c = [[NSMutableDictionary alloc] init];
    return c;
}
+ (void)daTrimCaches277 { /* build277 后台/内存警告清渲染缓存降驻留 */
    [[self daRenderCache] removeAllObjects];
    [[self daSegCache] removeAllObjects];
}
+ (NSMutableDictionary *)daSegCache {
    static NSMutableDictionary *c = nil;
    if (!c) c = [[NSMutableDictionary alloc] init];
    return c;
}
static UIColor *g_daThemeColor241 = nil;
static NSInteger g_daThemeGen241 = -1;
+ (void)setThemeColor241:(UIColor *)color gen:(NSInteger)gen {
    if (gen == g_daThemeGen241 && g_daThemeColor241) return;
    [g_daThemeColor241 release]; g_daThemeColor241 = [color retain];
    g_daThemeGen241 = gen;
    [[self daRenderCache] removeAllObjects]; /* 换主题旧色渲染全失效 */
}
+ (UIColor *)fg:(BOOL)dark {
    /* build252 深色气泡字没变色根因:主题色(深蓝灰)无条件盖过dark分支,
       深底深字。深色把主题色向白混78%保色相保对比,全模式同口径。 */
    if (g_daThemeColor241 && !dark) return g_daThemeColor241;
    if (!dark) return [UIColor colorWithRed:0.12 green:0.16 blue:0.22 alpha:1];
    if (g_daThemeColor241) {
        CGFloat r=0,g=0,b=0,a=1;
        BOOL ok = ((BOOL (*)(id, SEL, CGFloat *, CGFloat *, CGFloat *, CGFloat *))objc_msgSend)(
            g_daThemeColor241, @selector(getRed:green:blue:alpha:), &r, &g, &b, &a);
        if (ok) return [UIColor colorWithRed:r+(1-r)*0.78 green:g+(1-g)*0.78 blue:b+(1-b)*0.78 alpha:1];
    }
    return [UIColor colorWithRed:0.93 green:0.93 blue:0.95 alpha:1];
}
+ (void)appendInline:(NSMutableAttributedString *)out text:(NSString *)text size:(CGFloat)size dark:(BOOL)dark bold:(BOOL)bold {
    /* build208 旧版每字符substringFromIndex:i复制剩余全文,O(n^2),
       长历史消息主线程卡数秒被watchdog静默杀(无CRASH)。改下标扫描,
       plain只记起点整段截取。 */
    NSUInteger i = 0, n = [text length], plainStart = 0;
    while (i < n) {
        unsigned short c = [text characterAtIndex:i];
        NSString *marker = nil; NSInteger kind = 0;
        if (c == '*' && i + 1 < n && [text characterAtIndex:i+1] == '*') { marker = @"**"; kind = 1; }
        else if (c == '`') { marker = @"`"; kind = 3; }
        else if (c == '*') { marker = @"*"; kind = 2; }
        else if (c == '[') { kind = 4; }
        if (kind == 4) {
            NSRange close = [text rangeOfString:@"](" options:0 range:NSMakeRange(i, n - i)];
            NSRange end = close.location == NSNotFound ? close
                : [text rangeOfString:@")" options:0 range:NSMakeRange(close.location, n - close.location)];
            if (close.location != NSNotFound && end.location != NSNotFound && end.location > close.location) {
                if (i > plainStart) [self flush:out plain:[text substringWithRange:NSMakeRange(plainStart, i-plainStart)] size:size dark:dark bold:bold italic:NO code:NO];
                NSString *label = [text substringWithRange:NSMakeRange(i+1, close.location-i-1)];
                NSString *url = [text substringWithRange:NSMakeRange(close.location+2, end.location-close.location-2)];
                NSMutableDictionary *attrs = [NSMutableDictionary dictionary];
                [attrs setObject:(bold ? [UIFont boldSystemFontOfSize:size] : [UIFont systemFontOfSize:size]) forKey:NSFontAttributeName];
                [attrs setObject:[self fg:dark] forKey:NSForegroundColorAttributeName]; /* build241 链接跟主题 */
                NSURL *u = [NSURL URLWithString:url];
                if (u) [attrs setObject:u forKey:NSLinkAttributeName];
                NSAttributedString *seg = [[NSAttributedString alloc] initWithString:label attributes:attrs];
                [out appendAttributedString:seg]; [seg release];
                i = end.location + 1; plainStart = i;
                continue;
            }
        }
        if (marker) {
            NSUInteger after = i + [marker length];
            if (after < n) {
                NSRange end = [text rangeOfString:marker options:0 range:NSMakeRange(after, n-after)];
                if (end.location != NSNotFound && end.location > after) {
                    if (i > plainStart) [self flush:out plain:[text substringWithRange:NSMakeRange(plainStart, i-plainStart)] size:size dark:dark bold:bold italic:NO code:NO];
                    [self flush:out plain:[text substringWithRange:NSMakeRange(after, end.location-after)] size:size dark:dark bold:(bold || kind == 1) italic:(kind == 2) code:(kind == 3)];
                    i = end.location + [marker length]; plainStart = i;
                    continue;
                }
            }
        }
        i++;
    }
    if (n > plainStart) [self flush:out plain:[text substringWithRange:NSMakeRange(plainStart, n-plainStart)] size:size dark:dark bold:bold italic:NO code:NO];
}
+ (void)flush:(NSMutableAttributedString *)out plain:(NSString *)text size:(CGFloat)size dark:(BOOL)dark
         bold:(BOOL)bold italic:(BOOL)italic code:(BOOL)code {
    NSMutableDictionary *attrs = [NSMutableDictionary dictionary];
    UIFont *font;
    if (code) font = [UIFont fontWithName:@"Menlo" size:size - 1];
    else if (bold) font = [UIFont boldSystemFontOfSize:size];
    else if (italic) font = [UIFont italicSystemFontOfSize:size];
    else font = [UIFont systemFontOfSize:size];
    if (!font) font = [UIFont systemFontOfSize:size];
    [attrs setObject:font forKey:NSFontAttributeName];
    [attrs setObject:[self fg:dark] /* build241 代码字跟主题 */
              forKey:NSForegroundColorAttributeName];
    if (code) [attrs setObject:(dark ? [UIColor colorWithRed:0.20 green:0.20 blue:0.22 alpha:1]
                                      : [UIColor colorWithRed:0.95 green:0.95 blue:0.96 alpha:1])
                        forKey:NSBackgroundColorAttributeName];
    NSAttributedString *seg = [[NSAttributedString alloc] initWithString:text attributes:attrs];
    [out appendAttributedString:seg]; [seg release];
}
+ (NSAttributedString *)render:(NSString *)md baseSize:(CGFloat)size dark:(BOOL)dark {
    if (!md) return [[[NSAttributedString alloc] initWithString:@""] autorelease];
    NSString *ck = [NSString stringWithFormat:@"%lu|%lu|%.1f|%d|%ld",
        (unsigned long)[md hash], (unsigned long)[md length], size, dark ? 1 : 0,
        (long)g_daThemeGen241]; /* build241 主题代次进缓存键 */
    NSAttributedString *hit = [[self daRenderCache] objectForKey:ck];
    if (hit) return [[hit retain] autorelease]; /* build350 缓存借指针:清缓存不悬空 */
    NSMutableAttributedString *out = [[NSMutableAttributedString alloc] initWithString:@""];
    NSArray *lines = [md componentsSeparatedByString:@"\n"];
    BOOL inCode = NO;
    for (NSUInteger li = 0; li < [lines count]; li++) {
        NSString *line = [lines objectAtIndex:li];
        NSString *trim = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if ([trim hasPrefix:@"```"]) {
            if (!inCode) {
                inCode = YES;
                NSString *lang = [[trim substringFromIndex:3]
                    stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"` \t"]];
                if ([lang length])
                    [self flush:out plain:[NSString stringWithFormat:@"%@\n", lang]
                           size:size - 2 dark:dark bold:YES italic:NO code:YES];
            } else if ([[trim stringByTrimmingCharactersInSet:
                          [NSCharacterSet characterSetWithCharactersInString:@"` \t"]] length] == 0) {
                inCode = NO; /* only a bare fence closes; ``` inside code stays */
            } else {
                [self flush:out plain:[line stringByAppendingString:@"\n"] size:size - 1 dark:dark bold:NO italic:NO code:NO];
            }
            continue;
        }
        if (inCode) {
            [self flush:out plain:[line stringByAppendingString:@"\n"] size:size - 1 dark:dark bold:NO italic:NO code:NO];
            continue;
        }
        if ([trim length] == 0) { [self flush:out plain:@"\n" size:size dark:dark bold:NO italic:NO code:NO]; continue; }
        if ([trim isEqualToString:@"---"] || [trim isEqualToString:@"***"]) {
            [self flush:out plain:@"────────\n" size:size dark:dark bold:NO italic:NO code:NO]; continue;
        }
        NSInteger heading = 0;
        while (heading < 6 && [line length] > (NSUInteger)heading &&
               [[line substringWithRange:NSMakeRange((NSUInteger)heading, 1)] isEqualToString:@"#"]) heading++;
        if (heading > 0 && [line length] > (NSUInteger)heading &&
            [[line substringWithRange:NSMakeRange((NSUInteger)heading, 1)] isEqualToString:@" "]) {
            CGFloat hs = size + (heading == 1 ? 7 : heading == 2 ? 5 : heading == 3 ? 3 : 1);
            [self appendInline:out text:[line substringFromIndex:(NSUInteger)heading + 1] size:hs dark:dark bold:YES];
            [self flush:out plain:@"\n" size:size dark:dark bold:NO italic:NO code:NO];
            continue;
        }
        if ([trim length] >= 2 && [trim hasPrefix:@"|"] && [trim hasSuffix:@"|"]) { /* build253 单|行length-2下溢崩 */
            if ([trim containsString:@"---"]) continue; /* separator row */
            NSString *row = [[trim substringWithRange:NSMakeRange(1, [trim length] - 2)]
                stringByReplacingOccurrencesOfString:@"|" withString:@"  │  "];
            [self appendInline:out text:row size:size - 1 dark:dark bold:NO];
            [self flush:out plain:@"\n" size:size - 1 dark:dark bold:NO italic:NO code:NO];
            continue;
        }
        NSString *prefix = @"";
        NSString *body = line;
        if ([trim hasPrefix:@"- "] || [trim hasPrefix:@"* "]) { prefix = @"•  "; body = [trim substringFromIndex:2]; }
        else if ([trim hasPrefix:@"> "]) { prefix = @"│ "; body = [trim substringFromIndex:2]; }
        else {
            /* numbered list 1. 2. ... */
            NSRange dot = [trim rangeOfString:@". "];
            if (dot.location != NSNotFound && dot.location > 0 && dot.location <= 3) {
                NSString *num = [trim substringToIndex:dot.location];
                if ([num integerValue] > 0) { prefix = [num stringByAppendingString:@".  "]; body = [trim substringFromIndex:dot.location + 2]; }
            }
        }
        if ([prefix length]) [self flush:out plain:prefix size:size dark:dark bold:NO italic:NO code:NO];
        [self appendInline:out text:body size:size dark:dark bold:NO];
        [self flush:out plain:@"\n" size:size dark:dark bold:NO italic:NO code:NO];
    }
    /* paragraph spacing */
    NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
    [ps setLineSpacing:3]; [ps setParagraphSpacing:4];
    if ([out length]) [out addAttribute:NSParagraphStyleAttributeName value:ps range:NSMakeRange(0, [out length])];
    [ps release];
    if ([[self daRenderCache] count] > 48 /* perf470 流式大文本缓存封顶48,防内存爬升 */) [[self daRenderCache] removeAllObjects];
    [[self daRenderCache] setObject:out forKey:ck];
    return [out autorelease];
}
+ (CGFloat)heightFor:(NSAttributedString *)s width:(CGFloat)w {
    if (!s || [s length] == 0 || !(w > 0) || w > 100000) return 0; /* NaN/无限宽不进 boundingRect */
    CGRect r = [s boundingRectWithSize:CGSizeMake(w, CGFLOAT_MAX)
        options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading context:nil];
    return r.size.height;
}

+ (NSDictionary *)seg:(NSString *)type lang:(NSString *)lang text:(NSString *)text {
    return [self seg:type lang:lang text:text runnable:NO];
}
+ (NSDictionary *)seg:(NSString *)type lang:(NSString *)lang text:(NSString *)text runnable:(BOOL)run {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    [d setObject:type forKey:@"type"]; [d setObject:lang forKey:@"lang"];
    [d setObject:text forKey:@"text"];
    [d setObject:(run ? @"1" : @"0") forKey:@"runnable"];
    return d;
}
/* Code header chrome that leaked as plain text lines before a fence
   ("html / 复制 / 下载 / 运行", 1.1.8): strip the trailing chrome run from
   the text buffer, recover lang + runnable. Defensive twin of the bridge
   strip, for content scraped before the bridge fix / other providers. */
+ (NSString *)inferLang:(NSString *)code {
    /* build337 lang缺失按内容推断:跳BOM/注释/xml声明,首512字内
       出现<!DOCTYPE/<html/<svg即可运行,不要求恰在首字 */
    NSString *s = [code stringByTrimmingCharactersInSet:
        [NSCharacterSet characterSetWithCharactersInString:
            @" \t\n\r\ufeff"]];
    NSString *low = [s lowercaseString];
    NSUInteger scan337 = [low length] < 512 ? [low length] : 512;
    NSString *head337 = [low substringToIndex:scan337];
    if ([head337 rangeOfString:@"<!doctype"].location != NSNotFound ||
        [head337 rangeOfString:@"<html"].location != NSNotFound)
        return @"html";
    if ([head337 rangeOfString:@"<svg"].location != NSNotFound)
        return @"svg";
    if ([low hasPrefix:@"<?xml"]) return @"xml";
    return @"code";
}
+ (BOOL)isChromeAction:(NSString *)t {
    NSArray *acts = [NSArray arrayWithObjects:@"复制", @"下载", @"运行", @"复制代码",
                     @"Copy", @"Download", @"Run", @"Copy code", nil];
    return [acts containsObject:t];
}
+ (NSString *)stripChromeTail:(NSString *)buf lang:(NSString **)langOut runnable:(BOOL *)runOut {
    NSArray *lines = [buf componentsSeparatedByString:@"\n"];
    NSInteger end = (NSInteger)[lines count];
    NSInteger actions = 0; NSString *foundLang = nil; BOOL foundRun = NO;
    while (end > 0) {
        NSString *t = [[lines objectAtIndex:(NSUInteger)end - 1]
            stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if ([t length] == 0) { end--; continue; }
        if ([self isChromeAction:t]) {
            actions++;
            if ([t isEqualToString:@"运行"] || [t isEqualToString:@"Run"]) foundRun = YES;
            end--; continue;
        }
        /* single-line chrome: "html 复制 下载 运行" */
        NSArray *toks = [t componentsSeparatedByString:@" "];
        NSInteger acts = 0; BOOL allChrome = [toks count] >= 2;
        for (NSUInteger i = 0; i < [toks count]; i++) {
            NSString *tok = [toks objectAtIndex:i];
            if ([tok length] == 0) continue;
            if ([self isChromeAction:tok]) {
                acts++;
                if ([tok isEqualToString:@"运行"] || [tok isEqualToString:@"Run"]) foundRun = YES;
            } else if (i == 0 && [tok length] <= 20) foundLang = [tok lowercaseString];
            else allChrome = NO;
        }
        if (allChrome && acts >= 1) { actions += acts; end--; continue; }
        /* lone language label directly above the action lines */
        if (actions >= 2 && [t length] <= 20 &&
            [t rangeOfString:@" "].location == NSNotFound) {
            foundLang = [t lowercaseString]; end--;
        }
        break;
    }
    if (actions < 2 && !foundLang) return buf; /* not chrome, keep body */
    if (actions < 1) return buf;
    if (foundLang && langOut) *langOut = foundLang;
    if (foundRun && runOut) *runOut = YES;
    NSMutableString *kept = [NSMutableString string];
    for (NSInteger i = 0; i < end; i++) {
        if ([kept length]) [kept appendString:@"\n"];
        [kept appendString:[lines objectAtIndex:(NSUInteger)i]];
    }
    return kept;
}
+ (NSArray *)segmentsFor:(NSString *)md {
    if (![md length]) return [NSArray array];
    NSString *ck = [NSString stringWithFormat:@"%lu|%lu",
        (unsigned long)[md hash], (unsigned long)[md length]];
    NSArray *hit = [[self daSegCache] objectForKey:ck];
    if (hit) return [[hit retain] autorelease]; /* build350 缓存借指针:清缓存不悬空 */
    /* build337 无围栏整段html/svg文档(lang缺失)也成可运行代码段,
       底排运行找得到;正文以文档头开头且有闭合/足够长才判 */
    { NSString *trim337 = [md stringByTrimmingCharactersInSet:
          [NSCharacterSet characterSetWithCharactersInString:@" \t\n\r\ufeff"]];
      NSString *low337 = [trim337 lowercaseString];
      NSString *inf337 = [self inferLang:trim337];
      BOOL docHead337 = [low337 hasPrefix:@"<!doctype"] ||
          [low337 hasPrefix:@"<html"] || [low337 hasPrefix:@"<svg"] ||
          [low337 hasPrefix:@"<!--"];
      BOOL docBody337 = [low337 rangeOfString:@"</html>"].location != NSNotFound ||
          [low337 rangeOfString:@"</svg>"].location != NSNotFound ||
          [trim337 length] > 200;
      if (docHead337 && docBody337 && ![inf337 isEqualToString:@"code"] &&
          [low337 rangeOfString:@"```"].location == NSNotFound) {
          NSArray *docSegs337 = [NSArray arrayWithObject:
              [self seg:@"code" lang:inf337 text:trim337 runnable:YES]];
          if ([[self daSegCache] count] > 48 /* perf470 流式大文本缓存封顶48,防内存爬升 */) [[self daSegCache] removeAllObjects];
          [[self daSegCache] setObject:docSegs337 forKey:ck];
          return [[docSegs337 retain] autorelease]; /* build350 */
      } }
    NSMutableArray *segs = [NSMutableArray array];
    NSArray *lines = [md componentsSeparatedByString:@"\n"];
    NSMutableString *buf = [NSMutableString string];
    BOOL inCode = NO;
    unsigned short fenceChar = 0; NSUInteger fenceLen = 0;
    NSString *lang = @""; BOOL runnable = NO;
    for (NSUInteger li = 0; li < [lines count]; li++) {
        NSString *line = [lines objectAtIndex:li];
        NSString *trim = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        /* fence = 3+ backticks or tildes at line start (bridge may lengthen) */
        unsigned short fc = 0; NSUInteger fl = 0;
        if ([trim length] >= 3) {
            unsigned short c0 = [trim characterAtIndex:0];
            if (c0 == '`' || c0 == '~') {
                while (fl < [trim length] && [trim characterAtIndex:fl] == c0) fl++;
                if (fl >= 3) fc = c0;
            }
        }
        if (!inCode && fc) {
            NSString *rest = [[trim substringFromIndex:fl]
                stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            NSRange sp = [rest rangeOfString:@" "];
            lang = [sp.location == NSNotFound ? rest : [rest substringToIndex:sp.location] lowercaseString];
            /* fence info "<lang>[ run]": run only if the page offered it */
            runnable = [rest isEqualToString:@"run"] ||
                       [rest hasSuffix:@" run"] ||
                       [lang isEqualToString:@"html"] || [lang isEqualToString:@"svg"] ||
                       [lang isEqualToString:@"xml"] || [lang isEqualToString:@"python"] ||
                       [lang isEqualToString:@"py"] || [lang isEqualToString:@"python3"] ||
                       [lang isEqualToString:@"js"] || [lang isEqualToString:@"javascript"];
                       /* build348 python/js本地真跑给运行钮 */
            NSString *chromeLang = nil; BOOL chromeRun = NO;
            NSString *cleaned = [self stripChromeTail:buf lang:&chromeLang runnable:&chromeRun];
            if (chromeLang && ([lang length] == 0 || [lang isEqualToString:@"code"]))
                lang = chromeLang;
            if (chromeRun) runnable = YES;
            NSString *t = [cleaned stringByTrimmingCharactersInSet:
                [NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if ([t length])
                [segs addObject:[self seg:@"text" lang:@"" text:[[cleaned copy] autorelease]]];
            [buf setString:@""];
            inCode = YES; fenceChar = fc; fenceLen = fl;
            continue;
        }
        if (inCode && fc == fenceChar && fl >= fenceLen &&
            [[trim substringFromIndex:fl] stringByTrimmingCharactersInSet:
                [NSCharacterSet whitespaceCharacterSet]] != nil &&
            [[[trim substringFromIndex:fl] stringByTrimmingCharactersInSet:
                [NSCharacterSet whitespaceCharacterSet]] length] == 0) {
            { NSString *inf337 = [self inferLang:buf];
              /* build348 已标python/js不被劫持;build337 内容推断优先于缺失/错标lang */
              NSString *fl2 = ([lang isEqualToString:@"python"] || [lang isEqualToString:@"py"] ||
                               [lang isEqualToString:@"js"] || [lang isEqualToString:@"javascript"])
                  ? lang : ([inf337 isEqualToString:@"code"]
                  ? ([lang length] ? lang : inf337) : inf337);
              BOOL run2 = runnable || [fl2 isEqualToString:@"html"] || [fl2 isEqualToString:@"svg"] || [fl2 isEqualToString:@"xml"] || [fl2 isEqualToString:@"python"] || [fl2 isEqualToString:@"py"] || [fl2 isEqualToString:@"js"] || [fl2 isEqualToString:@"javascript"];
              [segs addObject:[self seg:@"code" lang:fl2 text:[[buf copy] autorelease] runnable:run2]]; }
            [buf setString:@""]; inCode = NO; lang = @"";
            continue;
        }
        if ([buf length]) [buf appendString:@"\n"];
        [buf appendString:line];
    }
    if (inCode) { /* streaming: unclosed fence still renders as code block */
        { NSString *inf337 = [self inferLang:buf];
              /* build348 已标python/js不被劫持;build337 内容推断优先于缺失/错标lang */
              NSString *fl2 = ([lang isEqualToString:@"python"] || [lang isEqualToString:@"py"] ||
                               [lang isEqualToString:@"js"] || [lang isEqualToString:@"javascript"])
                  ? lang : ([inf337 isEqualToString:@"code"]
                  ? ([lang length] ? lang : inf337) : inf337);
              BOOL run2 = runnable || [fl2 isEqualToString:@"html"] || [fl2 isEqualToString:@"svg"] || [fl2 isEqualToString:@"xml"] || [fl2 isEqualToString:@"python"] || [fl2 isEqualToString:@"py"] || [fl2 isEqualToString:@"js"] || [fl2 isEqualToString:@"javascript"];
              [segs addObject:[self seg:@"code" lang:fl2 text:[[buf copy] autorelease] runnable:run2]]; }
    } else {
        NSString *t = [buf stringByTrimmingCharactersInSet:
            [NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if ([t length])
            [segs addObject:[self seg:@"text" lang:@"" text:[[buf copy] autorelease]]];
    }
    if ([[self daSegCache] count] > 48 /* perf470 流式大文本缓存封顶48,防内存爬升 */) [[self daSegCache] removeAllObjects];
    [[self daSegCache] setObject:segs forKey:ck];
    return [[segs retain] autorelease]; /* build350 */
}
@end
