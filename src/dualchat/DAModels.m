#import "DAModels.h"
@interface NSNumber (DA337) /* build337 桩头无声明补真签名 */
+ (id)numberWithUnsignedInteger:(NSUInteger)v;
- (NSUInteger)unsignedIntegerValue;
@end

static NSString *strOr(NSDictionary *d, NSString *k) {
    id v = [d objectForKey:k];
    return [v isKindOfClass:[NSString class]] ? v : @"";
}

@implementation DASource
@synthesize title=_title, url=_url, site=_site, date=_date, snippet=_snippet, icon=_icon;
- (void)dealloc { [_title release]; [_url release]; [_site release]; [_date release]; [_snippet release]; [_icon release]; [super dealloc]; }
@end

@implementation DAMessage
@synthesize role=_role, content=_content, thinking=_thinking, sources=_sources,
            attachments=_attachments, messageId=_messageId, searchInfo=_searchInfo, pending=_pending, sendFailed=_sendFailed, liked=_liked, disliked=_disliked, baseline=_baseline, fullLen322=_fullLen322, sendAcked=_sendAcked, providerId=_providerId, conversationId=_conversationId, thinkSecs337=_thinkSecs337;
- (id)init { self = [super init]; if (self) _baseline = -1; return self; }
- (id)initWithDictionary:(NSDictionary *)dict index:(NSInteger)index {
    self = [super init];
    if (self) {
        _role = [strOr(dict, @"role") copy];
        if ([_role length] == 0) { [_role release]; _role = [@"assistant" copy]; }
        _content = [strOr(dict, @"content") copy];
        if (![_content length]) { /* build251 content不丢:text/body/markdown兜底 */
            NSString *alt = strOr(dict, @"text");
            if (![alt length]) alt = strOr(dict, @"body");
            if (![alt length]) alt = strOr(dict, @"markdown");
            if ([alt length]) { [_content release]; _content = [alt copy]; }
        }
        _thinking = [strOr(dict, @"thinking") copy];
        _searchInfo = [strOr(dict, @"searchInfo") copy];
        NSString *mid = strOr(dict, @"messageId");
        _messageId = [([mid length] ? mid : [NSString stringWithFormat:@"%@_%ld", _role, (long)index]) copy];
        NSMutableArray *srcs = [NSMutableArray array];
        id raw = [dict objectForKey:@"sources"];
        if ([raw isKindOfClass:[NSArray class]]) {
            for (NSUInteger i = 0; i < [raw count]; i++) {
                id sd = [raw objectAtIndex:i];
                if (![sd isKindOfClass:[NSDictionary class]]) continue;
                NSString *title = strOr(sd, @"title");
                NSString *url = strOr(sd, @"url");
                NSString *bare = [title stringByTrimmingCharactersInSet:
                    [NSCharacterSet whitespaceCharacterSet]];
                BOOL chipTitle = NO;
                {
                    NSString *t = bare;
                    if ([t hasPrefix:@"-"]) t = [t substringFromIndex:1];
                    if ([t hasPrefix:@"["] && [t hasSuffix:@"]"] && [t length] > 2)
                        t = [t substringWithRange:NSMakeRange(1, [t length] - 2)];
                    chipTitle = [t length] > 0 && [t length] <= 3 &&
                        [[t stringByTrimmingCharactersInSet:
                          [NSCharacterSet decimalDigitCharacterSet]] length] == 0;
                }
                if (chipTitle) {
                    /* citation chip, not a source: keep only with a real
                       URL, titled by its host; never show "1. -2" */
                    NSString *host = [[NSURL URLWithString:url] host];
                    if (![host length]) continue;
                    title = host;
                }
                if (![title length] && ![url length]) continue;
                DASource *s = [[DASource alloc] init];
                s.title = title; s.url = url;
                s.site = strOr(sd, @"site"); s.date = strOr(sd, @"date");
                s.snippet = strOr(sd, @"snippet"); s.icon = strOr(sd, @"icon");
                if (![s.site length]) { NSString *h = [[NSURL URLWithString:url] host]; if ([h length]) s.site = h; }
                [srcs addObject:s]; [s release];
            }
        }
        _sources = [srcs copy];
        /* build207 附件类型清洗:元素非NSDictionary/值非NSString
           会在签名与cell objectForKey:处unrecognized selector静默崩 */
        { NSMutableArray *atts = [NSMutableArray array];
          id att = [dict objectForKey:@"attachments"];
          if ([att isKindOfClass:[NSArray class]]) {
              for (NSUInteger ai = 0; ai < [att count]; ai++) {
                  id ad = [att objectAtIndex:ai];
                  if (![ad isKindOfClass:[NSDictionary class]]) continue;
                  NSMutableDictionary *clean = [NSMutableDictionary dictionary];
                  NSArray *keys = [ad allKeys];
                  for (NSUInteger ki = 0; ki < [keys count]; ki++) {
                      id k = [keys objectAtIndex:ki]; id v = [ad objectForKey:k];
                      if ([k isKindOfClass:[NSString class]] &&
                          ([v isKindOfClass:[NSString class]] || [v isKindOfClass:[NSNumber class]]))
                          [clean setObject:v forKey:k];
                  }
                  [atts addObject:clean];
              }
          }
          _attachments = [atts copy]; }
        id lk = [dict objectForKey:@"liked"]; _liked = [lk isKindOfClass:[NSNumber class]] && [lk boolValue];
        id dk = [dict objectForKey:@"disliked"]; _disliked = [dk isKindOfClass:[NSNumber class]] && [dk boolValue];
        _pending = NO; _sendFailed = NO; _baseline = -1; _sendAcked = NO;
        _providerId = [strOr(dict, @"providerId") copy]; /* build331 */
        _conversationId = [strOr(dict, @"conversationId") copy];
    }
    return self;
}
- (void)dealloc {
    [_role release]; [_content release]; [_thinking release]; [_sources release];
    [_attachments release]; [_messageId release]; [_searchInfo release];
    [_providerId release]; [_conversationId release]; [super dealloc]; /* build331 */
}
@end

@implementation DAConversation
@synthesize convId=_convId, title=_title, active=_active, group=_group;
- (id)initWithDictionary:(NSDictionary *)dict index:(NSInteger)index {
    self = [super init];
    if (self) {
        NSString *cid = strOr(dict, @"id");
        _convId = [([cid length] ? cid : [NSString stringWithFormat:@"conv_%ld", (long)index]) copy];
        _title = [strOr(dict, @"title") copy];
        _group = [strOr(dict, @"group") copy]; /* build422 */
        id a = [dict objectForKey:@"active"];
        _active = [a isKindOfClass:[NSNumber class]] && [a boolValue];
    }
    return self;
}
- (void)dealloc { [_convId release]; [_title release]; [_group release]; [super dealloc]; }
@end


/* build233 图片仍重复:截图里同一张生成图先在正文气泡里,隔着新一轮
   对话又在末尾多一条空正文图片气泡——相邻去重管不到非相邻副本。
   图片身份按URL长token比对(缩略/原图不同host/query/尺寸段仍共享
   图片hash token),空正文助手条的图片若已出现在任一带正文助手条
   (或更早的空正文条)里,整条丢弃;带正文的真回复永不丢。 */
static NSSet *daImgTokens233(NSDictionary *at) {
    if (![[at objectForKey:@"kind"] isEqualToString:@"image"]) return nil;
    NSString *u = [at objectForKey:@"url"];
    if (![u isKindOfClass:[NSString class]] || ![u length]) u = [at objectForKey:@"cover"];
    if (![u isKindOfClass:[NSString class]] || ![u length]) return nil;
    NSMutableSet *out = [NSMutableSet set];
    if ([u hasPrefix:@"data:"]) {
        [out addObject:[NSString stringWithFormat:@"data:%lu:%@",
            (unsigned long)[u length],
            [u length] > 160 ? [u substringWithRange:NSMakeRange(64, 96)] : u]];
        return out;
    }
    NSString *path = u;
    NSRange q = [path rangeOfString:@"?"]; if (q.location != NSNotFound) path = [path substringToIndex:q.location];
    q = [path rangeOfString:@"#"]; if (q.location != NSNotFound) path = [path substringToIndex:q.location];
    NSArray *parts = [path componentsSeparatedByCharactersInSet:
        [NSCharacterSet characterSetWithCharactersInString:@"/~_-."]];
    for (NSUInteger i = 0; i < [parts count]; i++) {
        NSString *t = [[parts objectAtIndex:i] lowercaseString];
        if ([t length] >= 12) [out addObject:t];
    }
    if (![out count] && [path length] > 12) [out addObject:[path lowercaseString]];
    return [out count] ? out : nil;
}
static BOOL daImgSame233(NSSet *a, NSSet *b) {
    if (!a || !b) return NO;
    for (NSString *t in a) if ([b containsObject:t]) return YES;
    return NO;
}

static NSString *daStripOpt460(NSString *s) {
    NSString *t = [DAMessageMerger normalize:s ?: @""];
    if ([t length] >= 3) {
        unichar c0 = [t characterAtIndex:0], c1 = [t characterAtIndex:1];
        if (((c0 >= 'A' && c0 <= 'Z') || (c0 >= 'a' && c0 <= 'z')) &&
            (c1 == '.' || c1 == ')' || c1 == ':' || c1 == 0x3001))
            t = [DAMessageMerger normalize:[t substringFromIndex:2]];
    }
    return t;
}
static BOOL daWeakAnchor460(DAMessage *local, DAMessage *cand) {
    NSArray *generic = [NSArray arrayWithObjects:@"图片",@"附件",@"文件",
        @"视频",@"文档",@"音频",@"image",@"file",@"video",nil];
    for (NSUInteger a = 0; a < [local.attachments count]; a++) {
        NSString *nm = [[local.attachments objectAtIndex:a]
            objectForKey:@"name"];
        if (![nm isKindOfClass:[NSString class]] || [nm length] < 4)
            continue;
        NSString *base = [[nm lastPathComponent]
            stringByDeletingPathExtension];
        if ([generic containsObject:nm] || [generic containsObject:base])
            continue;
        if ([cand.content rangeOfString:nm].location != NSNotFound)
            return YES;
        for (NSUInteger b = 0; b < [cand.attachments count]; b++) {
            NSString *cn = [[cand.attachments objectAtIndex:b]
                objectForKey:@"name"];
            if ([cn isKindOfClass:[NSString class]] &&
                [cn isEqualToString:nm]) return YES;
        }
    }
    NSString *lt = daStripOpt460(local.content);
    NSString *ct = daStripOpt460(cand.content);
    if ([lt length] >= 3 && [lt isEqualToString:ct]) return YES;
    if ([lt length] >= 4 && [ct length] > [lt length] &&
        [ct rangeOfString:lt].location != NSNotFound) return YES;
    if ([ct length] >= 4 && [lt length] > [ct length] &&
        [lt rangeOfString:ct].location != NSNotFound) return YES;
    return NO;
}
@implementation DAMessageMerger
+ (NSString *)normalize:(NSString *)s {
    if (!s) return @"";
    NSString *t = [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    /* collapse internal whitespace runs */
    NSMutableString *out = [NSMutableString stringWithCapacity:[t length]];
    BOOL lastSpace = NO;
    for (NSUInteger i = 0; i < [t length]; i++) {
        NSString *ch = [t substringWithRange:NSMakeRange(i, 1)];
        BOOL sp = [ch isEqualToString:@" "] || [ch isEqualToString:@"\n"] || [ch isEqualToString:@"\t"] || [ch isEqualToString:@"\r"];
        if (sp) { if (!lastSpace) [out appendString:@" "]; lastSpace = YES; }
        else { [out appendString:ch]; lastSpace = NO; }
    }
    return out;
}
+ (NSArray *)mergeScraped:(NSArray *)scraped pending:(NSMutableArray *)pending {
    scraped = [[scraped copy] autorelease]; /* build350 快照持有,合并期源数组改动不释放条 */
    NSArray *pendingSnap350 = pending ? [[pending copy] autorelease] : nil;
    (void)pendingSnap350; /* pending摘除时已匹配条本轮池内恒活 */
    /* build313 重复去重按ID不按内容:同messageId+同角色只留第一条
       (桥两路刮取同条重复入表);用户真连发两条相同内容ID不同
       (序号位不同)不误杀,纯内容相同永不杀。 */
    { NSMutableArray *dd0 = [NSMutableArray array];
      NSMutableDictionary *seen313 = [NSMutableDictionary dictionary];
      for (NSUInteger i = 0; i < [scraped count]; i++) {
        DAMessage *m = [scraped objectAtIndex:i];
        NSString *k = [NSString stringWithFormat:@"%@|%@",
            m.role ?: @"", m.messageId ?: @""];
        NSNumber *at313 = [m.messageId length]
            ? [seen313 objectForKey:k] : nil;
        if (at313) {
            /* build337 同ID留富条:反应徽标条抢同ID在前(空/纯emoji)
               时旧版留第一条删真图文条;后条正文+附件更富则换位保留 */
            DAMessage *old337 = [dd0 objectAtIndex:[at313 unsignedIntegerValue]];
            NSUInteger richOld337 = [[self normalize:old337.content] length] +
                [old337.attachments count] * 1000 + [old337.thinking length];
            NSUInteger richNew337 = [[self normalize:m.content] length] +
                [m.attachments count] * 1000 + [m.thinking length];
            if (richNew337 > richOld337)
                [dd0 replaceObjectAtIndex:[at313 unsignedIntegerValue]
                               withObject:m];
            continue;
        }
        if ([m.messageId length])
            [seen313 setObject:[NSNumber numberWithUnsignedInteger:[dd0 count]]
                        forKey:k];
        [dd0 addObject:m];
      }
      scraped = dd0; }
    /* build222 视频多加载一个原生兜底:相邻同角色、空正文条的附件
       (kind+link/url/name)全含于上一条=同一视频卡重复气泡,丢空条。
       桥侧已去重,这里防任一桥漏网;真多视频附件不同保留。 */
    { NSMutableArray *dd = [NSMutableArray array];
      for (NSUInteger i = 0; i < [scraped count]; i++) {
        DAMessage *m = [scraped objectAtIndex:i];
        DAMessage *prev = [dd lastObject];
        BOOL dup = NO;
        /* build337 空正文附件去重只限助手:用户连发图片/反应后
           图文拆条不按kind子集误删用户原图 */
        if (prev && [m.role isEqualToString:@"assistant"] &&
            [prev.role isEqualToString:m.role] &&
            [[self normalize:m.content] length] == 0 && [m.attachments count]) {
            dup = YES;
            for (NSUInteger a = 0; a < [m.attachments count] && dup; a++) {
                NSDictionary *at = [m.attachments objectAtIndex:a];
                NSString *key = [NSString stringWithFormat:@"%@|%@",
                    [at objectForKey:@"kind"] ?: @"",
                    [at objectForKey:@"link"] ?: ([at objectForKey:@"url"] ?: ([at objectForKey:@"name"] ?: @""))];
                BOOL found = NO;
                for (NSUInteger b = 0; b < [prev.attachments count]; b++) {
                    NSDictionary *bt = [prev.attachments objectAtIndex:b];
                    NSString *bk = [NSString stringWithFormat:@"%@|%@",
                        [bt objectForKey:@"kind"] ?: @"",
                        [bt objectForKey:@"link"] ?: ([bt objectForKey:@"url"] ?: ([bt objectForKey:@"name"] ?: @""))];
                    if ([bk isEqualToString:key]) { found = YES; break; }
                }
                if (!found) dup = NO;
            }
            /* build232 图片重复气泡原生兜底:精确key对不上(占位/blob
               url不稳定)时,空正文条附件数<=上一条且kind全含=副本丢弃 */
            if (!dup && [m.attachments count] <= [prev.attachments count]) {
                dup = YES;
                for (NSUInteger a = 0; a < [m.attachments count] && dup; a++) {
                    NSString *kind = [[m.attachments objectAtIndex:a] objectForKey:@"kind"] ?: @"";
                    BOOL hasKind = NO;
                    for (NSUInteger b = 0; b < [prev.attachments count]; b++)
                        if ([([[prev.attachments objectAtIndex:b] objectForKey:@"kind"] ?: @"") isEqualToString:kind])
                            { hasKind = YES; break; }
                    if (!hasKind) dup = NO;
                }
            }
        }
        if (!dup) [dd addObject:m];
      }
      scraped = dd; }
    /* build233 非相邻图片副本全局去重 + 同气泡内同图只留一张 */
    { NSMutableArray *bodyImgToks = [NSMutableArray array]; /* 带正文助手条的图片token集 */
      for (NSUInteger i = 0; i < [scraped count]; i++) {
        DAMessage *m = [scraped objectAtIndex:i];
        if (![m.role isEqualToString:@"assistant"]) continue;
        /* 同气泡内重复图(不同query/尺寸)只留第一张 */
        if ([m.attachments count] > 1) {
            NSMutableArray *keepA = [NSMutableArray array];
            NSMutableArray *keepT = [NSMutableArray array];
            for (NSUInteger a = 0; a < [m.attachments count]; a++) {
                NSDictionary *at = [m.attachments objectAtIndex:a];
                NSSet *tk = daImgTokens233(at);
                BOOL dupA = NO;
                if (tk) for (NSUInteger b = 0; b < [keepT count]; b++)
                    if (daImgSame233(tk, [keepT objectAtIndex:b])) { dupA = YES; break; }
                if (!dupA) { [keepA addObject:at]; if (tk) [keepT addObject:tk]; }
            }
            if ([keepA count] != [m.attachments count]) m.attachments = keepA;
        }
        if ([[self normalize:m.content] length] == 0) continue;
        for (NSUInteger a = 0; a < [m.attachments count]; a++) {
            NSSet *tk = daImgTokens233([m.attachments objectAtIndex:a]);
            if (tk) [bodyImgToks addObject:tk];
        }
      }
      NSMutableArray *dd2 = [NSMutableArray array];
      NSMutableArray *emptyImgToks = [NSMutableArray array];
      for (NSUInteger i = 0; i < [scraped count]; i++) {
        DAMessage *m = [scraped objectAtIndex:i];
        BOOL drop = NO;
        if ([m.role isEqualToString:@"assistant"] &&
            [[self normalize:m.content] length] == 0 &&
            [[self normalize:m.thinking] length] == 0 &&
            [m.attachments count]) {
            drop = YES;
            for (NSUInteger a = 0; a < [m.attachments count] && drop; a++) {
                NSSet *tk = daImgTokens233([m.attachments objectAtIndex:a]);
                if (!tk) { drop = NO; break; } /* 非图片/无URL附件不误删 */
                BOOL found = NO;
                for (NSUInteger b = 0; b < [bodyImgToks count] && !found; b++)
                    found = daImgSame233(tk, [bodyImgToks objectAtIndex:b]);
                for (NSUInteger b = 0; b < [emptyImgToks count] && !found; b++)
                    found = daImgSame233(tk, [emptyImgToks objectAtIndex:b]);
                if (!found) drop = NO;
            }
            if (!drop)
                for (NSUInteger a = 0; a < [m.attachments count]; a++) {
                    NSSet *tk = daImgTokens233([m.attachments objectAtIndex:a]);
                    if (tk) [emptyImgToks addObject:tk];
                }
        }
        if (!drop) [dd2 addObject:m];
      }
      scraped = dd2; }
    /* build307 连续两个回复都有图片会串(原生兜底,同六桥口径):
       上一助手回复的附件串入下一回复,本条有自有附件时剥掉与
       上条重复的附件;本条只有重复附件不剥防误删真重复。 */
    { DAMessage *lastAsst307 = nil;
      for (NSUInteger i = 0; i < [scraped count]; i++) {
        DAMessage *m = [scraped objectAtIndex:i];
        if (![m.role isEqualToString:@"assistant"]) continue;
        if (lastAsst307 && [m.attachments count] > 1) {
            NSMutableArray *own307 = [NSMutableArray array];
            for (NSUInteger a = 0; a < [m.attachments count]; a++) {
                NSDictionary *at = [m.attachments objectAtIndex:a];
                NSString *ka = [NSString stringWithFormat:@"%@|%@",
                    [at objectForKey:@"kind"] ?: @"",
                    [at objectForKey:@"link"] ?: ([at objectForKey:@"url"] ?: ([at objectForKey:@"name"] ?: @""))];
                NSSet *tk = daImgTokens233(at);
                BOOL dup307 = NO;
                for (NSUInteger b = 0; b < [lastAsst307.attachments count] && !dup307; b++) {
                    NSDictionary *bt = [lastAsst307.attachments objectAtIndex:b];
                    NSString *kb = [NSString stringWithFormat:@"%@|%@",
                        [bt objectForKey:@"kind"] ?: @"",
                        [bt objectForKey:@"link"] ?: ([bt objectForKey:@"url"] ?: ([bt objectForKey:@"name"] ?: @""))];
                    if ([ka length] > 1 && [ka isEqualToString:kb]) dup307 = YES;
                    else if (tk && daImgSame233(tk, daImgTokens233(bt))) dup307 = YES;
                }
                if (!dup307) [own307 addObject:at];
            }
            if ([own307 count] && [own307 count] < [m.attachments count])
                m.attachments = own307;
        }
        lastAsst307 = m;
      } }
    /* build321 搜索/思考段拆泡顶动:「正在搜索资料…/找到N篇资料」
       单独成助手泡插入顶一次,正文泡再插入又顶一次。相邻助手条
       前条是短搜索/思考状态文、后条有正文时折叠:状态文进后条
       searchInfo(原地胶囊),只留正文一条,不插新行。真两条回复
       (前条长正文)不折。 */
    { NSMutableArray *fold321 = [NSMutableArray array];
      for (NSUInteger i = 0; i < [scraped count]; i++) {
        DAMessage *m = [scraped objectAtIndex:i];
        DAMessage *next321 = i + 1 < [scraped count]
            ? [scraped objectAtIndex:i + 1] : nil;
        NSString *c321 = [self normalize:m.content];
        BOOL status321 = [m.role isEqualToString:@"assistant"] &&
            [c321 length] > 0 && [c321 length] < 40 &&
            ([c321 rangeOfString:@"篇资料"].location != NSNotFound ||
             [c321 rangeOfString:@"正在搜索"].location != NSNotFound ||
             [c321 rangeOfString:@"搜索中"].location != NSNotFound ||
             [c321 rangeOfString:@"思考中"].location != NSNotFound);
        if (status321 && next321 &&
            [next321.role isEqualToString:@"assistant"] &&
            [[self normalize:next321.content] length] > 0) {
            if (![next321.searchInfo length]) next321.searchInfo = m.content;
            continue; /* 状态条折叠进正文条,不单独成泡 */
        }
        [fold321 addObject:m];
      }
      scraped = fold321; }
    NSMutableArray *result = [NSMutableArray arrayWithArray:scraped];
    if (!pending || [pending count] == 0) return result;
    NSInteger scrapedCount = (NSInteger)[scraped count];
    /* scraped user positions (index in scraped order) + normalized text */
    NSMutableArray *userPos = [NSMutableArray array];
    NSMutableArray *userTexts = [NSMutableArray array];
    for (NSInteger i = 0; i < scrapedCount; i++) {
        DAMessage *m = [scraped objectAtIndex:(NSUInteger)i];
        if ([m.role isEqualToString:@"user"]) {
            [userPos addObject:[NSNumber numberWithInteger:i]];
            [userTexts addObject:[self normalize:m.content]];
        }
    }
    /* trailing assistant run start: fallback insert coord for unknown baseline */
    NSInteger trailingStart = scrapedCount;
    while (trailingStart > 0) {
        DAMessage *m = [scraped objectAtIndex:(NSUInteger)(trailingStart - 1)];
        if ([m.role isEqualToString:@"user"]) break;
        trailingStart--;
    }
    NSMutableArray *stillPending = [NSMutableArray array];
    NSMutableArray *stillCoord = [NSMutableArray array]; /* insert coord in scraped coords */
    NSInteger cursor = 0; /* next scraped index eligible for matching */
    for (NSUInteger i = 0; i < [pending count]; i++) {
        DAMessage *p = [pending objectAtIndex:i];
        NSString *pt = [self normalize:p.content];
        NSInteger floorPos = cursor;
        /* build330 刮回缩表时baseline>刮回条数,发出条其实已在
           刮回靠前位置,旧口径floor越界永不匹配,pending再插入
           一份=同条重复气泡。缩表时放宽到游标后全表匹配(顺序
           游标仍推进,同文连发按出现次数逐条对齐不误杀)。 */
        if (p.baseline > floorPos && p.baseline <= scrapedCount)
            floorPos = p.baseline;
        BOOL matched = NO;
        for (NSUInteger j = 0; j < [userTexts count]; j++) {
            NSInteger pos = [[userPos objectAtIndex:j] integerValue];
            if (pos < floorPos) continue;
            DAMessage *cand460 = [scraped objectAtIndex:(NSUInteger)pos];
            /* 空文附件条不认任意空文 user,只认附件名弱锚点;
               选项标题带/不带字母前缀互认(baseline+游标门内) */
            if (([pt length] &&
                 [[userTexts objectAtIndex:j] isEqualToString:pt]) ||
                daWeakAnchor460(p, cand460)) {
                cursor = pos + 1; matched = YES; break;
            }
        }
        if (!matched && !p.pending && !p.sendFailed &&
            ![p.attachments count] && [pt length] > 2) {
            /* build339 settled只解发送中,不删本地条:带附件/短文
               刮回未匹配保留本地,防图文条消失只剩回复 */
        } else if (!matched) {
            NSInteger coord = p.baseline >= 0 ? p.baseline : -1; /* -1: assign below */
            if (coord > scrapedCount) coord = scrapedCount;
            [stillPending addObject:p];
            [stillCoord addObject:[NSNumber numberWithInteger:coord]];
        }
    }
    /* Unknown-baseline pendings: spread them before the trailing assistant
       run, one per reply, so U1 A1 U2 A2 interleaves instead of grouping.
       One unknown + history: lands before the last (its own) reply. */
    {
        NSInteger trailingCount = scrapedCount - trailingStart;
        NSInteger unknownCount = 0;
        for (NSUInteger i = 0; i < [stillCoord count]; i++)
            if ([[stillCoord objectAtIndex:i] integerValue] < 0) unknownCount++;
        NSInteger span = unknownCount < trailingCount ? unknownCount : trailingCount;
        NSInteger unknownIdx = 0;
        for (NSUInteger i = 0; i < [stillCoord count]; i++) {
            if ([[stillCoord objectAtIndex:i] integerValue] >= 0) continue;
            NSInteger coord = trailingCount == 0 ? scrapedCount
                                                 : scrapedCount - span + unknownIdx;
            if (coord < 0) coord = 0;
            if (coord > scrapedCount) coord = scrapedCount;
            [stillCoord replaceObjectAtIndex:i withObject:[NSNumber numberWithInteger:coord]];
            unknownIdx++;
        }
    }
    [pending removeAllObjects];
    [pending addObjectsFromArray:stillPending];
    /* Insert unmatched pendings at their baseline coord (before the reply
       that followed them), in send order. Final index = coord + pendings
       already inserted at coord <= this coord. Never append-all-at-end:
       that grouped every assistant above every local user bubble (1.1.5). */
    NSMutableArray *insertedCoords = [NSMutableArray array];
    for (NSUInteger i = 0; i < [stillPending count]; i++) {
        NSInteger coord = [[stillCoord objectAtIndex:i] integerValue];
        NSInteger shift = 0;
        for (NSUInteger j = 0; j < [insertedCoords count]; j++)
            if ([[insertedCoords objectAtIndex:j] integerValue] <= coord) shift++;
        NSInteger at = coord + shift;
        if (at < 0) at = 0;
        if (at > (NSInteger)[result count]) at = (NSInteger)[result count];
        [result insertObject:[stillPending objectAtIndex:i] atIndex:(NSUInteger)at];
        [insertedCoords addObject:[NSNumber numberWithInteger:coord]];
    }
    return result;
}
@end
