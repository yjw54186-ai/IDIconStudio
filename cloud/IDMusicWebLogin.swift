// coda.ui.openWebSession:隔离 WKWebView 登录页,finish 条件
// (cookie 名出现 / URL 前缀)满足后回 Cookie 与最终地址。
import Foundation
import UIKit
import WebKit

@MainActor
enum IDMWebLogin {
    static func present(options: IDMJSON,
                        completion: @escaping (Result<IDMJSON, Error>) -> Void) {
        guard let urlString = options["url"] as? String,
              let url = URL(string: urlString) else {
            completion(.failure(IDMError.message("登录地址无效"))); return
        }
        let finish = options["finish"] as? IDMJSON ?? [:]
        var cookieNames: [String] = []
        if let s = finish["cookie"] as? String { cookieNames = [s] }
        if let arr = finish["cookie"] as? [String] { cookieNames = arr }
        var urlPrefixes: [String] = []
        if let s = finish["urlPrefix"] as? String { urlPrefixes = [s] }
        if let arr = finish["urlPrefix"] as? [String] { urlPrefixes = arr }

        let timeout = min(max(
            (options["timeout"] as? NSNumber)?.doubleValue ?? 300,
            30), 900)
        let vc = IDMWebLoginController(
            url: url, timeout: timeout,
            userAgent: options["userAgent"] as? String,
            title: options["title"] as? String ?? "登录",
            cookieNames: cookieNames, urlPrefixes: urlPrefixes,
            completion: completion)
        guard let top = topViewController() else {
            completion(.failure(IDMError.message("无可用窗口,请重试")))
            return
        }
        let nav = UINavigationController(rootViewController: vc)
        nav.modalPresentationStyle = .fullScreen
        if top.isBeingPresented || top.isBeingDismissed {
            // 转场中 present 会被吞:稍后重试一次。
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                guard let retryTop = topViewController(),
                      !retryTop.isBeingPresented else {
                    completion(.failure(
                        IDMError.message("登录页打开失败,请重试")))
                    return
                }
                retryTop.present(nav, animated: true)
            }
        } else {
            top.present(nav, animated: true)
        }
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
        var top = scenes.flatMap(\.windows)
            .first(where: \.isKeyWindow)?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}

@MainActor
private final class IDMWebLoginController: UIViewController,
                                           WKNavigationDelegate {
    private let url: URL
    private let timeout: TimeInterval
    private var deadline = Date.distantFuture
    private let userAgent: String?
    private let cookieNames: [String]
    private let urlPrefixes: [String]
    private let completion: (Result<IDMJSON, Error>) -> Void
    private var webView: WKWebView!
    private var finished = false
    private var pollTimer: Timer?

    init(url: URL, timeout: TimeInterval = 300,
         userAgent: String?, title: String,
         cookieNames: [String], urlPrefixes: [String],
         completion: @escaping (Result<IDMJSON, Error>) -> Void) {
        self.url = url; self.timeout = timeout
        self.userAgent = userAgent
        self.cookieNames = cookieNames; self.urlPrefixes = urlPrefixes
        self.completion = completion
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .cancel, target: self,
            action: #selector(cancel))
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        webView = WKWebView(frame: view.bounds, configuration: config)
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.navigationDelegate = self
        if let userAgent { webView.customUserAgent = userAgent }
        view.addSubview(webView)
        webView.load(URLRequest(url: url))
        deadline = Date().addingTimeInterval(timeout)
        pollTimer = Timer.scheduledTimer(
            withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkFinish() }
        }
    }

    @objc private func cancel() {
        finish(.failure(IDMError.message("cancelled:用户取消登录")))
    }

    private func checkFinish() {
        guard !finished else { return }
        if Date() > deadline {
            finish(.failure(IDMError.message(
                "timeout:网页登录超时,请重试")))
            return
        }
        let current = webView.url?.absoluteString ?? ""
        // URL 前缀按 scheme/host/path 解析比对,不认字符串伪前缀。
        if let cur = webView.url, urlPrefixes.contains(where: {
            guard let want = URL(string: $0) else {
                return current.hasPrefix($0)
            }
            return cur.scheme?.lowercased() == want.scheme?.lowercased()
                && cur.host?.lowercased() == want.host?.lowercased()
                && cur.path.hasPrefix(want.path)
        }) {
            collectCookies(); return
        }
        guard !cookieNames.isEmpty else { return }
        webView.configuration.websiteDataStore.httpCookieStore
            .getAllCookies { [weak self] cookies in
                MainActor.assumeIsolated {
                    guard let self, !self.finished else { return }
                    // 强验证:目标 Cookie 必须有非空值才算登录完成。
                    if cookies.contains(where: {
                        self.cookieNames.contains($0.name)
                            && !$0.value.isEmpty
                    }) { self.collectCookies() }
                }
            }
    }

    private func collectCookies() {
        webView.configuration.websiteDataStore.httpCookieStore
            .getAllCookies { [weak self] cookies in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    let rows: [IDMJSON] = cookies.map { cookie in
                        var row: IDMJSON = [
                            "name": cookie.name, "value": cookie.value,
                            "domain": cookie.domain, "path": cookie.path,
                            "secure": cookie.isSecure,
                            "httpOnly": cookie.isHTTPOnly]
                        if let exp = cookie.expiresDate {
                            row["expires"] = exp.timeIntervalSince1970
                        }
                        return row
                    }
                    self.finish(.success([
                        "url": self.webView.url?.absoluteString ?? "",
                        "cookies": rows]))
                }
            }
    }

    private func finish(_ result: Result<IDMJSON, Error>) {
        guard !finished else { return }
        finished = true
        pollTimer?.invalidate()
        dismiss(animated: true) { self.completion(result) }
    }

    func webView(_ webView: WKWebView,
                 didFinish navigation: WKNavigation!) {
        checkFinish()
    }
    func webView(_ webView: WKWebView,
                 didFail navigation: WKNavigation!,
                 withError error: Error) {
        if (error as NSError).code == NSURLErrorCancelled { return }
        finish(.failure(IDMError.message(
            "登录页加载失败:\(error.localizedDescription),请重试")))
    }
    func webView(_ webView: WKWebView,
                 didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        if (error as NSError).code == NSURLErrorCancelled { return }
        finish(.failure(IDMError.message(
            "登录页加载失败:\(error.localizedDescription),请重试")))
    }
}
