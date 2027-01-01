/* Minimal Foundation declarations for Linux cross-compile (no iOS SDK headers).
#pragma clang diagnostic ignored "-Wprotocol"
   Only the API surface this app uses; values match real Foundation. */
#ifndef DA_FOUNDATION_H
#define DA_FOUNDATION_H
typedef signed char BOOL;
#define YES ((BOOL)1)
#define NO ((BOOL)0)
#ifndef nil
#define nil ((void*)0)
#endif
#ifndef NULL
#define NULL ((void*)0)
#endif
typedef long NSInteger;
typedef unsigned long NSUInteger;
typedef double NSTimeInterval;
typedef unsigned short unichar;
typedef struct { NSUInteger location; NSUInteger length; } NSRange;
static inline NSRange NSMakeRange(NSUInteger loc, NSUInteger len){ NSRange r; r.location=loc; r.length=len; return r; }
#define NSNotFound ((NSInteger)9223372036854775807L)
typedef struct { double x; double y; } CGPoint;
typedef struct { double width; double height; } CGSize;
typedef struct { CGPoint origin; CGSize size; } CGRect;
static inline CGPoint CGPointMake(double x,double y){ CGPoint p; p.x=x; p.y=y; return p; }
static inline CGSize CGSizeMake(double w,double h){ CGSize s; s.width=w; s.height=h; return s; }
static inline CGRect CGRectMake(double x,double y,double w,double h){ CGRect r; r.origin.x=x; r.origin.y=y; r.size.width=w; r.size.height=h; return r; }
#define CGRectZero ((CGRect){{0,0},{0,0}})
#define CGPointZero ((CGPoint){0,0})
#define CGSizeZero ((CGSize){0,0})
typedef struct CGColor *CGColorRef;
typedef struct { double top; double left; double bottom; double right; } UIEdgeInsets;
static inline UIEdgeInsets UIEdgeInsetsMake(double t,double l,double b,double r){ UIEdgeInsets e; e.top=t;e.left=l;e.bottom=b;e.right=r; return e; }
#define UIEdgeInsetsZero ((UIEdgeInsets){0,0,0,0})
typedef double CGFloat;
#define CGFLOAT_MAX 1.7976931348623157e308

@class NSString, NSArray, NSDictionary, NSError, NSURL, NSNotification;
@protocol NSObject; /* forward only: defining system protocols in-image can clash with system protocol objects at load */
@interface NSObject { Class isa; }
+ (id)alloc;
+ (id)new;
- (id)init;
- (void)dealloc;
- (id)retain;
- (void)release;
- (id)autorelease;
- (id)copy;
- (id)mutableCopy;
- (NSUInteger)retainCount;
- (BOOL)isEqual:(id)object;
- (NSUInteger)hash;
- (NSString *)description;
- (id)performSelector:(SEL)aSelector;
- (id)performSelector:(SEL)aSelector withObject:(id)object;
- (void)performSelector:(SEL)aSelector withObject:(id)arg afterDelay:(NSTimeInterval)delay;
+ (void)cancelPreviousPerformRequestsWithTarget:(id)target selector:(SEL)sel object:(id)arg;
- (BOOL)respondsToSelector:(SEL)aSelector;
- (BOOL)isKindOfClass:(Class)aClass;
+ (Class)class;
- (Class)class;
@end
@interface NSAutoreleasePool : NSObject
@end
void *objc_autoreleasePoolPush(void);
void objc_autoreleasePoolPop(void *pool);

typedef enum { NSUTF8StringEncoding = 4 } NSStringEncoding;
typedef enum { NSCaseInsensitiveSearch = 1, NSLiteralSearch = 2 } NSStringCompareOptions;
@interface NSString : NSObject
+ (id)string;
+ (id)stringWithFormat:(NSString *)format, ...;
+ (id)stringWithUTF8String:(const char *)str;
+ (id)stringWithContentsOfFile:(NSString *)path encoding:(NSStringEncoding)enc error:(NSError **)err;
- (id)initWithData:(id)data encoding:(NSStringEncoding)enc;
- (NSUInteger)length;
- (unsigned short)characterAtIndex:(NSUInteger)idx;
- (BOOL)isEqualToString:(NSString *)s;
- (NSString *)stringByAppendingString:(NSString *)s;
- (NSString *)stringByAppendingFormat:(NSString *)format, ...;
- (NSString *)stringByTrimmingCharactersInSet:(id)set;
- (NSArray *)componentsSeparatedByString:(NSString *)sep;
- (NSRange)rangeOfString:(NSString *)s;
- (NSRange)rangeOfString:(NSString *)s options:(NSStringCompareOptions)mask;
- (NSRange)rangeOfString:(NSString *)s options:(NSUInteger)mask range:(NSRange)r;
- (NSString *)substringWithRange:(NSRange)r;
- (NSString *)substringFromIndex:(NSUInteger)idx;
- (NSString *)substringToIndex:(NSUInteger)idx;
- (BOOL)hasPrefix:(NSString *)s;
- (BOOL)hasSuffix:(NSString *)s;
- (BOOL)containsString:(NSString *)s;
- (const char *)UTF8String;
- (id)dataUsingEncoding:(NSStringEncoding)enc;
- (double)doubleValue;
- (NSInteger)integerValue;
- (BOOL)boolValue;
- (NSString *)lowercaseString;
- (NSString *)stringByReplacingOccurrencesOfString:(NSString *)t withString:(NSString *)r;
- (BOOL)writeToFile:(NSString *)path atomically:(BOOL)flag encoding:(NSStringEncoding)enc error:(NSError **)err;
@end
@interface NSMutableString : NSString
+ (id)stringWithCapacity:(NSUInteger)cap;
+ (id)stringWithString:(NSString *)s;
- (void)appendString:(NSString *)s;
- (void)appendFormat:(NSString *)format, ...;
- (void)setString:(NSString *)s;
@end
@interface NSCharacterSet : NSObject
+ (id)whitespaceAndNewlineCharacterSet;
+ (id)whitespaceCharacterSet;
+ (id)decimalDigitCharacterSet;
+ (id)characterSetWithCharactersInString:(NSString *)s;
@end
@interface NSNumber : NSObject
+ (id)numberWithBool:(BOOL)v;
+ (id)numberWithInteger:(NSInteger)v;
+ (id)numberWithDouble:(double)v;
- (BOOL)boolValue;
- (NSInteger)integerValue;
- (double)doubleValue;
@end
@interface NSData : NSObject
- (NSUInteger)length;
@end
@interface NSArray : NSObject
+ (id)array;
+ (id)arrayWithObject:(id)o;
+ (id)arrayWithObjects:(id)first, ...;
+ (id)arrayWithArray:(NSArray *)a;
- (NSUInteger)count;
- (id)objectAtIndex:(NSUInteger)i;
- (id)firstObject;
- (id)lastObject;
- (BOOL)containsObject:(id)o;
- (NSUInteger)indexOfObject:(id)o;
- (id)objectAtIndexedSubscript:(NSUInteger)i;
- (id)initWithObjects:(id)first, ...;
- (id)initWithArray:(NSArray *)a;
@end
@interface NSMutableArray : NSArray
+ (id)arrayWithCapacity:(NSUInteger)cap;
- (void)addObject:(id)o;
- (void)addObjectsFromArray:(NSArray *)a;
- (void)insertObject:(id)o atIndex:(NSUInteger)i;
- (void)removeObjectAtIndex:(NSUInteger)i;
- (void)removeObject:(id)o;
- (void)removeAllObjects;
- (void)replaceObjectAtIndex:(NSUInteger)i withObject:(id)o;
@end
@interface NSDictionary : NSObject
+ (id)dictionary;
+ (id)dictionaryWithObject:(id)o forKey:(id)k;
+ (id)dictionaryWithObjects:(const id [])objs forKeys:(const id [])keys count:(NSUInteger)cnt;
+ (id)dictionaryWithObjectsAndKeys:(id)first, ...;
- (id)objectForKey:(id)k;
- (id)objectForKeyedSubscript:(id)k;
- (NSUInteger)count;
- (NSArray *)allKeys;
@end
@interface NSMutableDictionary : NSDictionary
+ (id)dictionaryWithCapacity:(NSUInteger)cap;
- (void)setObject:(id)o forKey:(id)k;
- (void)removeObjectForKey:(id)k;
- (void)removeAllObjects;
@end
@interface NSSet : NSObject
+ (id)set;
- (BOOL)containsObject:(id)o;
- (NSUInteger)count;
@end
@interface NSMutableSet : NSSet
+ (id)setWithCapacity:(NSUInteger)cap;
- (void)addObject:(id)o;
- (void)removeObject:(id)o;
- (void)removeAllObjects;
@end
extern NSString * const NSLocalizedDescriptionKey;
NSString *NSHomeDirectory(void);
@interface NSException : NSObject
- (NSString *)name; - (NSString *)reason; - (NSArray *)callStackSymbols;
@end
typedef void (*NSUncaughtExceptionHandler)(NSException *exception);
void NSSetUncaughtExceptionHandler(NSUncaughtExceptionHandler handler);
@interface NSError : NSObject
+ (id)errorWithDomain:(NSString *)d code:(NSInteger)c userInfo:(NSDictionary *)u;
- (NSString *)localizedDescription;
- (NSInteger)code;
- (NSString *)domain;
@end
@interface NSURL : NSObject
+ (id)URLWithString:(NSString *)s;
+ (id)fileURLWithPath:(NSString *)p;
- (NSString *)absoluteString;
- (NSString *)scheme;
- (NSString *)path;
- (NSString *)host;
- (NSString *)query;
- (NSString *)pathExtension;
- (NSString *)lastPathComponent;
@end
@interface NSURLResponse : NSObject
- (NSURL *)URL;
- (NSString *)MIMEType;
- (NSString *)suggestedFilename;
@end
@interface NSHTTPURLResponse : NSURLResponse
- (NSDictionary *)allHeaderFields;
- (NSInteger)statusCode;
@end
@interface NSProgress : NSObject
- (long long)completedUnitCount;
- (long long)totalUnitCount;
@end
@interface NSURLRequest : NSObject
+ (id)requestWithURL:(NSURL *)u;
- (NSURL *)URL;
@end
@interface NSFileManager : NSObject
+ (id)defaultManager;
- (BOOL)createDirectoryAtPath:(NSString *)path withIntermediateDirectories:(BOOL)flag attributes:(NSDictionary *)attrs error:(NSError **)err;
@end
@interface NSBundle : NSObject
+ (id)mainBundle;
- (NSString *)pathForResource:(NSString *)name ofType:(NSString *)ext;
@end
@interface NSIndexPath : NSObject
+ (id)indexPathForRow:(NSInteger)row inSection:(NSInteger)section;
- (NSInteger)row;
- (NSInteger)section;
@end
@interface NSUserDefaults : NSObject
+ (id)standardUserDefaults;
- (id)objectForKey:(NSString *)k;
- (NSString *)stringForKey:(NSString *)k;
- (void)setObject:(id)v forKey:(NSString *)k;
- (BOOL)synchronize;
@end
@interface NSNotification : NSObject
- (NSString *)name;
- (NSDictionary *)userInfo;
- (id)object;
@end
@interface NSNotificationCenter : NSObject
+ (id)defaultCenter;
- (void)addObserver:(id)obs selector:(SEL)sel name:(NSString *)name object:(id)obj;
- (void)removeObserver:(id)obs;
@end
typedef enum { NSJSONWritingPrettyPrinted = 1 } NSJSONWritingOptions;
@interface NSJSONSerialization : NSObject
+ (NSData *)dataWithJSONObject:(id)obj options:(NSJSONWritingOptions)opt error:(NSError **)err;
+ (id)JSONObjectWithData:(NSData *)data options:(NSUInteger)opt error:(NSError **)err;
+ (BOOL)isValidJSONObject:(id)obj;
@end
@interface NSValue : NSObject
- (CGRect)CGRectValue;
@end
@interface NSDate : NSObject
+ (id)date;
- (NSTimeInterval)timeIntervalSince1970;
@end
@interface NSAttributedString : NSObject
- (id)initWithString:(NSString *)s;
- (id)initWithString:(NSString *)s attributes:(NSDictionary *)attrs;
- (NSString *)string;
- (NSUInteger)length;
- (CGRect)boundingRectWithSize:(CGSize)size options:(NSInteger)opts context:(id)ctx;
@end
@interface NSMutableAttributedString : NSAttributedString
- (id)initWithString:(NSString *)s;
- (void)addAttribute:(NSString *)name value:(id)value range:(NSRange)r;
- (void)appendAttributedString:(NSAttributedString *)s;
@end
@interface NSParagraphStyle : NSObject
@end
@interface NSMutableParagraphStyle : NSParagraphStyle
- (void)setLineSpacing:(CGFloat)v;
- (void)setParagraphSpacing:(CGFloat)v;
- (void)setHeadIndent:(CGFloat)v;
- (void)setFirstLineHeadIndent:(CGFloat)v;
- (void)setLineBreakMode:(NSInteger)v;
@end
extern NSString * const NSFontAttributeName;
extern NSString * const NSForegroundColorAttributeName;
extern NSString * const NSBackgroundColorAttributeName;
extern NSString * const NSParagraphStyleAttributeName;
extern NSString * const NSUnderlineStyleAttributeName;
extern NSString * const NSLinkAttributeName;
NSString *NSStringFromClass(Class aClass);
Class NSClassFromString(NSString *name);
void NSLog(NSString *format, ...);
void *_Block_copy(const void *block);
void _Block_release(const void *block);
@interface NSThread : NSObject /* build422 桩头补:DABootLog分类需主接口,__has_include(<Foundation/Foundation.h>)被桩头自身触发无法靠守卫区分真SDK */
+ (BOOL)isMainThread;
@end
#endif
