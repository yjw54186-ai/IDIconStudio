/* Minimal WebKit declarations for Linux cross-compile. */
#pragma clang diagnostic ignored "-Wprotocol"
#ifndef DA_WEBKIT_H
#define DA_WEBKIT_H
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
@class WKWebView, WKNavigation, WKScriptMessage, WKUserContentController, WKWebViewConfiguration, WKFrameInfo, WKNavigationAction, WKNavigationResponse, WKDownload, WKWindowFeatures, WKSecurityOrigin;
typedef enum { WKUserScriptInjectionTimeAtDocumentStart=0, WKUserScriptInjectionTimeAtDocumentEnd=1 } WKUserScriptInjectionTime;
typedef enum { WKNavigationActionPolicyCancel=0, WKNavigationActionPolicyAllow=1,
               WKNavigationActionPolicyDownload=2 } WKNavigationActionPolicy;
typedef enum { WKNavigationResponsePolicyCancel=0, WKNavigationResponsePolicyAllow=1,
               WKNavigationResponsePolicyDownload=2 } WKNavigationResponsePolicy;
/* Values match real WebKit WKNavigationType. */
typedef enum { WKNavigationTypeLinkActivated=0, WKNavigationTypeFormSubmitted=1,
               WKNavigationTypeBackForward=2, WKNavigationTypeReload=3,
               WKNavigationTypeFormResubmitted=4, WKNavigationTypeOther=-1 } WKNavigationType;
@protocol WKScriptMessageHandler;
@protocol WKNavigationDelegate;
@protocol WKUIDelegate;
/* Bridge origin allowlist: real signatures from WebKit (WKSecurityOrigin/
   WKFrameInfo/WKScriptMessage frameInfo+webView). */
@interface WKSecurityOrigin : NSObject
- (NSString *)protocol;
- (NSString *)host;
- (NSInteger)port;
@end
@interface WKScriptMessage : NSObject
- (NSString *)name;
- (id)body;
- (WKFrameInfo *)frameInfo;
- (WKWebView *)webView;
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
+ (id)dataStoreForIdentifier:(id)identifier; /* iOS17+ 独立持久化 store */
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
- (WKFrameInfo *)sourceFrame;
- (WKFrameInfo *)targetFrame;
- (WKNavigationType)navigationType;
- (BOOL)shouldPerformDownload; /* iOS 14.2+ */
@end
@interface WKNavigationResponse : NSObject
- (NSURLResponse *)response;
- (BOOL)isForMainFrame;
- (BOOL)canShowMIMEType;
@end
@interface WKDownload : NSObject
- (NSURLRequest *)originalRequest;
- (NSProgress *)progress;
- (void)setDelegate:(id)d;
- (void)cancel:(void (^)(NSData *resumeData))completionHandler;
@end
@interface WKFrameInfo : NSObject
- (BOOL)isMainFrame;
- (NSURLRequest *)request;
- (WKSecurityOrigin *)securityOrigin;
- (WKWebView *)webView;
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
