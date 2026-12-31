/* Minimal WebKit declarations for Linux cross-compile. */
#pragma clang diagnostic ignored "-Wprotocol"
#ifndef DA_WEBKIT_H
#define DA_WEBKIT_H
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
@class WKWebView, WKNavigation, WKScriptMessage, WKUserContentController, WKWebViewConfiguration, WKFrameInfo, WKNavigationAction, WKWindowFeatures;
typedef enum { WKUserScriptInjectionTimeAtDocumentStart=0, WKUserScriptInjectionTimeAtDocumentEnd=1 } WKUserScriptInjectionTime;
typedef enum { WKNavigationActionPolicyCancel=0, WKNavigationActionPolicyAllow=1 } WKNavigationActionPolicy;
@protocol WKScriptMessageHandler;
@protocol WKNavigationDelegate;
@protocol WKUIDelegate;
@interface WKScriptMessage : NSObject
- (NSString *)name;
- (id)body;
@end
@interface WKUserScript : NSObject
- (id)initWithSource:(NSString *)src injectionTime:(WKUserScriptInjectionTime)t forMainFrameOnly:(BOOL)mainOnly;
@end
@interface WKUserContentController : NSObject
- (void)addScriptMessageHandler:(id)h name:(NSString *)name;
- (void)removeScriptMessageHandlerForName:(NSString *)name;
- (void)addUserScript:(WKUserScript *)s;
@end
@interface WKPreferences : NSObject
- (void)setJavaScriptEnabled:(BOOL)e;
- (void)setJavaScriptCanOpenWindowsAutomatically:(BOOL)e;
@end
@interface WKWebsiteDataStore : NSObject
+ (id)defaultDataStore;
+ (id)nonPersistentDataStore;
@end
@interface WKWebViewConfiguration : NSObject
- (void)setUserContentController:(WKUserContentController *)c;
- (WKUserContentController *)userContentController;
- (WKPreferences *)preferences;
- (void)setWebsiteDataStore:(WKWebsiteDataStore *)s;
- (void)setAllowsInlineMediaPlayback:(BOOL)a;
- (id)defaultWebpagePreferences;
@end
@interface WKNavigationAction : NSObject
- (NSURLRequest *)request;
- (WKFrameInfo *)targetFrame;
@end
@interface WKFrameInfo : NSObject
- (BOOL)isMainFrame;
@end
@interface WKWebView : UIView
- (id)initWithFrame:(CGRect)f configuration:(WKWebViewConfiguration *)c;
- (id)loadRequest:(NSURLRequest *)r;
- (id)loadHTMLString:(NSString *)html baseURL:(NSURL *)base;
- (void)reload;
- (void)stopLoading;
- (BOOL)isLoading;
- (NSURL *)URL;
- (NSString *)title;
- (void)setNavigationDelegate:(id)d;
- (void)setUIDelegate:(id)d;
- (void)setCustomUserAgent:(NSString *)ua;
- (NSString *)customUserAgent;
- (void)evaluateJavaScript:(NSString *)js completionHandler:(void (^)(id result, NSError *error))handler;
- (UIScrollView *)scrollView;
- (void)setAllowsBackForwardNavigationGestures:(BOOL)a;
- (void)setPageZoom:(double)z;
@end
#endif
