// SPDX-License-Identifier: AGPL-3.0-or-later
// IDIconStudio build419:DawnUI 播放器内页(批准预览)替代直接打开 Coda
// 全屏界面。内页在 CodaCore 模块内(cloud/IDDawnPlayer.swift,CI 注入),
// 功能用 Coda 源码:播放/队列/歌词/平台扫码登录/专辑/歌单。
// 本文件只做宿主外壳:顶部胶囊 / Chat 唱片入口点开全屏呈现,打开/关闭
// DawnUI gooey 弹簧从顶部入口位跟随放大/缩回;返回/收起在内页头部栏内,
// 不再悬浮挡内容。顶部胶囊播放状态经 stateJSON 跟随 Coda 播放。
// Coda(Wow-CaiCai/Coda,AGPL-3.0-or-later)声明见 NOTICE.md。
import CodaCore
import SwiftUI
import UIKit

@objc(IDCodaBridge)
public final class IDCodaBridge: NSObject {
    @MainActor private static var started = false
    @MainActor private static var presentRetryScheduled = false
    @MainActor private static var presentRetryGeneration = 0
    @MainActor private static var lifecycleObserversInstalled = false

    // 灵动岛/锁屏点按必须落到播放器(用户 2027-01-01 再次明确)。
    // iOS 26+ compact/minimal 点按常只普通激活 App,不投递
    // widgetURL/NSUserActivity;系统 Now Playing 岛更不带 URL。
    // 故三路并行:展开态 Link / widgetURL / NSUserActivity 精确入口,
    // 加回前台兜底——进后台时有曲目或 Live Activity 就布防,回前台
    // active 后开播放器。代价:有曲目时从桌面图标/任务切换回来也进
    // 播放器(与主流音乐 App 根页即播放器一致),收起即可回原页。
    // 手动待呈现重试仍在进后台作废,防旧重试与兜底叠弹。

    /// 入口原位(网页上报:顶部长胶囊/Chat 唱片圆钮),转场从此位
    /// 展开、收起缩回此位;未上报时用默认顶部胶囊位。
    nonisolated(unsafe) static var originRect: CGRect?
    @objc public static func present() {
        Task { @MainActor in presentMain(attempt: 0) }
    }
    @objc public static func present(x: Double, y: Double, w: Double, h: Double) {
        Task { @MainActor in
            if w >= 24, h >= 24, w <= 600, h <= 120, x >= 0, y >= 0 {
                originRect = CGRect(x: x, y: y, width: w, height: h)
            } else { originRect = nil }
            presentMain(attempt: 0)
        }
    }
    /// 灵动岛/锁屏 widgetURL 入口:冷启动/回前台转场可能超过
    /// 手动点开的 2 秒重试窗,单独给 10 秒,确保落到播放页。
    @MainActor private static var lastPresentFromURL = Date.distantPast
    @objc public static func presentFromURL() {
        Task { @MainActor in
            // build431 双入口去重(原生 URL 层之外再兜一层):同一次
            // 灵动岛/锁屏点按多路投递只起一条呈现链,防叠弹。
            guard Date().timeIntervalSince(lastPresentFromURL) > 1.5
            else { return }
            lastPresentFromURL = Date()
            pendingIslandReturn = false
            presentMain(attempt: 0, maxAttempts: 25)
        }
    }

    /// 网页层切界面时取消待呈现重试:点胶囊时转场未就绪排了重试,
    /// 用户已切到别的界面,重试再弹就是「切界面误进播放器」。
    @objc public static func cancelPendingPresent() {
        Task { @MainActor in
            // 灵动岛跳转刚触发 3s 内,网页切页的取消不许误杀跳转重试。
            if Date().timeIntervalSince(lastPresentFromURL) < 3 { return }
            presentRetryGeneration += 1
            presentRetryScheduled = false
        }
    }

    // 锁屏系统 Now Playing 卡点按是普通激活、不带 URL(日志无
    // openURL 记录证实),widgetURL 只覆盖自绘胶囊/灵动岛。区分
    // 锁屏卡点按与桌面图标打开:点卡时 App 在设备仍锁定时就开始
    // 回前台(isProtectedDataAvailable=false,等 FaceID),图标打开
    // 时已解锁。锁定时回前台且有曲目 -> 标记,解锁/激活后跳播放页。
    @MainActor private static var pendingLockScreenTap = false
    @MainActor private static var pendingIslandReturn = false
    @MainActor private static var islandJumpArmedAt = Date.distantPast

    /// Scene/AppDelegate 的 NSUserActivity 入口与冷启动检查统一走这里。
    @objc public static func handleLiveActivityTap() {
        presentFromURL()
    }
    /// 冷启动:进程被杀后点岛/锁屏进来可能不带 URL,但 Live Activity
    /// 还在。scene 连上后查一次,有活动就开播放器;无活动不打扰。
    @objc public static func prepareLiveActivityJump() {
        Task { @MainActor in
            installLifecycleObservers()
            if IDLiveActivityManager.hasExistingActivity {
                pendingIslandReturn = true
                islandJumpArmedAt = Date()
                if UIApplication.shared.applicationState == .active,
                   UIApplication.shared.isProtectedDataAvailable {
                    pendingIslandReturn = false
                    presentMain(attempt: 0, maxAttempts: 25)
                }
            }
        }
    }
    @MainActor private static func playerAlreadyPresented() -> Bool {
        var chain = topViewController()
        while let vc = chain {
            if vc is IDCodaHostController { return true }
            chain = vc.presentingViewController
        }
        return false
    }

    @MainActor
    private static func installLifecycleObservers() {
        guard !lifecycleObserversInstalled else { return }
        lifecycleObserversInstalled = true
        NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                presentRetryGeneration += 1
                presentRetryScheduled = false
                pendingLockScreenTap = false
                let json = IDDawnPlayerBridge.stateJSON()
                IDLiveActivityManager.sync(stateJSON: json)
                // 布防回前台兜底:有曲目/活动且播放器未在呈现链中。
                // 播放器已开着退后台,回来本来就在播放器,不重复弹。
                pendingIslandReturn = (!json.isEmpty ||
                    IDLiveActivityManager.hasExistingActivity) &&
                    !playerAlreadyPresented()
                islandJumpArmedAt = Date()
            }
        }
        NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                if !UIApplication.shared.isProtectedDataAvailable,
                   !IDDawnPlayerBridge.stateJSON().isEmpty {
                    pendingLockScreenTap = true
                }
                if IDLiveActivityManager.hasExistingActivity,
                   !playerAlreadyPresented() {
                    pendingIslandReturn = true
                    islandJumpArmedAt = Date()
                }
            }
        }
        for name in [UIApplication.didBecomeActiveNotification,
                     UIApplication.protectedDataDidBecomeAvailableNotification] {
            NotificationCenter.default.addObserver(
                forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated {
                    guard pendingLockScreenTap || pendingIslandReturn,
                          UIApplication.shared.isProtectedDataAvailable,
                          UIApplication.shared.applicationState == .active
                    else { return }
                    pendingLockScreenTap = false
                    pendingIslandReturn = false
                    // 与 widgetURL 精确入口去重:URL 已处理则不叠弹。
                    guard Date().timeIntervalSince(lastPresentFromURL) > 1.5
                    else { return }
                    lastPresentFromURL = Date()
                    presentMain(attempt: 0, maxAttempts: 25)
                }
            }
        }
    }

    // 空窗/转场中重试必须有上限且只跑一条链;0.15s 快速轮询,
    // URL 入口 25 次约 3.8s(旧版 0.4s×25=10s 白屏正是它)。
    @MainActor
    private static func scheduleRetry(attempt: Int, maxAttempts: Int,
                                      delay: TimeInterval) {
        guard attempt < maxAttempts else { return }
        if presentRetryScheduled { presentRetryGeneration += 1 }
        presentRetryScheduled = true
        let generation = presentRetryGeneration
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            MainActor.assumeIsolated {
                guard generation == presentRetryGeneration else { return }
                presentRetryScheduled = false
                presentMain(attempt: attempt + 1, maxAttempts: maxAttempts)
            }
        }
    }

    @MainActor
    private static func presentMain(attempt: Int, maxAttempts: Int = 13) {
        installLifecycleObservers()
        // 后台不排待呈现:排了会在点灵动岛/图标回前台时补弹,
        // 变成「点岛自动进播放器」。显式 idstudio://player 打开时
        // App 已在 inactive/前台转场中,不走这条丢弃。
        guard UIApplication.shared.applicationState != .background else {
            presentRetryGeneration += 1
            presentRetryScheduled = false
            return
        }
        // 点灵动岛/锁屏卡回前台时 URL 在 inactive 转场期就投递:
        // 此刻 present,UIKit 会把呈现挂起/丢弃,自定义转场快照又是
        // 空白,结果整屏白(浅蓝)约 10 秒重试窗耗尽也不进播放器
        // (2027-01-01 真机视频)。必须等真正 active 再呈现,
        // inactive 期快速重试(0.15s),激活瞬间立刻弹,不白等。
        if UIApplication.shared.applicationState != .active {
            scheduleRetry(attempt: attempt, maxAttempts: maxAttempts,
                          delay: 0.15)
            return
        }
        if !started {
            started = true
            RunLog.recordLaunch()
            PerformanceMonitor.shared.start()
            ShakeOrientationController.shared.activate()
        }
        func retry() {
            scheduleRetry(attempt: attempt, maxAttempts: maxAttempts,
                          delay: 0.15)
        }
        guard let top = topViewController(), top.view.window != nil
        else { retry(); return }
        // 播放器已在呈现链中(哪怕上面又盖了登录 sheet)不重复弹。
        var chain: UIViewController? = top
        while let vc = chain {
            if vc is IDCodaHostController {
                // 已打开就作废待重试,否则重试在用户收起后可能把播放器顶回来。
                presentRetryGeneration += 1
                presentRetryScheduled = false
                return
            }
            chain = vc.presentingViewController
        }
        guard !top.isBeingPresented, !top.isBeingDismissed else { retry(); return }
        presentRetryGeneration += 1
        presentRetryScheduled = false
        let host = IDCodaHostController()
        host.modalPresentationStyle = .fullScreen
        IDDawnTheme.shared.reload()
        host.view.backgroundColor = IDDawnTheme.shared.uiBg
        host.view.isOpaque = true
        host.transitioningDelegate = DawnGooeyTransition.shared
        top.present(host, animated: true)
        // 呈现校验:转场期 present 可能被 UIKit 静默丢弃,旧版
        // 不校验就收工,用户只看到白屏。0.8s 后宿主没挂上
        // presenting 链就重试(上限内),不无限弹。
        let gen = presentRetryGeneration
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            MainActor.assumeIsolated {
                guard gen == presentRetryGeneration,
                      host.presentingViewController == nil,
                      !host.isBeingPresented,
                      UIApplication.shared.applicationState == .active
                else { return }
                scheduleRetry(attempt: attempt, maxAttempts: maxAttempts,
                              delay: 0.15)
            }
        }
    }

    /// 顶部胶囊跟随:Coda 当前曲 JSON,无曲返回空串。主线程调用。
    @objc public static func stateJSON() -> String {
        // assumeIsolated 在非主线程直接崩溃;调用方 tick 在主线程,
        // 万一被后台线程调到,宁可回空串也不能崩。
        guard Thread.isMainThread else { return "" }
        return MainActor.assumeIsolated {
            installLifecycleObservers()
            let json = IDDawnPlayerBridge.stateJSON()
            // build431:播放中持续同步 Live Activity(管理器内节流),
            // 岛上是带 widgetURL 的活动而非系统 Now Playing。
            IDLiveActivityManager.sync(stateJSON: json)
            return json
        }
    }
    @objc public static func toggle() {
        Task { @MainActor in IDDawnPlayerBridge.toggle() }
    }
    @objc public static func next() {
        Task { @MainActor in IDDawnPlayerBridge.next() }
    }
    @objc public static func prev() {
        Task { @MainActor in IDDawnPlayerBridge.prev() }
    }

    /// 简单搜歌:Coda 全平台合并搜索,结果 JSON 数组回调网页层。
    @objc public static func search(_ query: String,
                                    completion: @escaping (String) -> Void) {
        Task { @MainActor in
            IDDawnPlayerBridge.search(query, completion: completion)
        }
    }
    @objc public static func playSearch(_ index: Int) {
        Task { @MainActor in IDDawnPlayerBridge.playSearch(index: index) }
    }

    @MainActor
    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        var top = scenes.flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}

/// DawnUI 播放器内页宿主:返回/收起在内页头部栏,不悬浮挡内容。
final class IDCodaHostController: UIHostingController<IDDawnPlayerView> {
    init() {
        super.init(rootView: IDDawnPlayerView(onClose: {}))
        rootView = IDDawnPlayerView(onClose: { [weak self] in
            self?.dismiss(animated: true)
        })
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// DawnUI gooey 打开/关闭(build421 修关闭动画):
/// 旧版三处问题:①收起时没把底层页面加回容器,缩小时背后是黑底矩形;
/// ②整页 scaleY=0.07 非等比压扁,封面/歌词全压变形;③cornerRadius 在
/// UIView 动画块里瞬跳 460,四角忽方忽圆。
/// 新版 DawnUI 裁切 morph:对播放器取快照放进圆角裁切窗,快照本身不动、
/// 不形变,只动画裁切窗在「顶部胶囊位 ↔ 全屏」之间开合,圆角用
/// CABasicAnimation 同步 27↔0,全程圆角、无黑底、无重影;收起最后
/// 25% 才淡出交接给真实顶部胶囊。减弱动态效果时只交叉淡入淡出。
final class DawnGooeyTransition: NSObject, UIViewControllerTransitioningDelegate {
    nonisolated(unsafe) static let shared = DawnGooeyTransition()

    func animationController(forPresented presented: UIViewController,
                             presenting: UIViewController,
                             source: UIViewController) -> UIViewControllerAnimatedTransitioning? {
        Animator(presenting: true)
    }

    func animationController(forDismissed dismissed: UIViewController) -> UIViewControllerAnimatedTransitioning? {
        Animator(presenting: false)
    }

    private final class Animator: NSObject, UIViewControllerAnimatedTransitioning {
        let presenting: Bool
        init(presenting: Bool) { self.presenting = presenting }

        func transitionDuration(using context: UIViewControllerContextTransitioning?) -> TimeInterval {
            if UIAccessibility.isReduceMotionEnabled { return 0.25 }
            return presenting ? 0.46 : 0.42
        }

        /// 顶部播放胶囊位(与网页层胶囊同位:头像右侧、状态栏下方)。
        private func capsuleRect(in bounds: CGRect) -> CGRect {
            if let r = IDCodaBridge.originRect,
               r.maxX <= bounds.width + 2, r.maxY <= bounds.height {
                return r
            }
            return CGRect(x: bounds.width * 0.14, y: 64,
                          width: bounds.width * 0.72, height: 54)
        }
        /// 小入口(Chat 唱片圆钮)先拉成长胶囊再展开/缩短回原位,
        /// 不直接在长胶囊位消失。
        private func longCapsule(for target: CGRect, in bounds: CGRect) -> CGRect {
            let w = bounds.width * 0.72, h: CGFloat = 54
            return CGRect(x: (bounds.width - w) / 2,
                          y: target.midY - h / 2, width: w, height: h)
        }

        private func animateCornerRadius(_ view: UIView, from: CGFloat,
                                         to: CGFloat, duration: TimeInterval) {
            view.layer.cornerCurve = .continuous
            view.layer.cornerRadius = to
            let anim = CABasicAnimation(keyPath: "cornerRadius")
            anim.fromValue = from
            anim.toValue = to
            anim.duration = duration
            anim.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1, 0.36, 1)
            view.layer.add(anim, forKey: "dawnCornerRadius")
        }

        func animateTransition(using context: UIViewControllerContextTransitioning) {
            let container = context.containerView
            let bounds = container.bounds
            let capsule = capsuleRect(in: bounds)
            let duration = transitionDuration(using: context)
            let reduceMotion = UIAccessibility.isReduceMotionEnabled

            if presenting {
                guard let to = context.viewController(forKey: .to) else {
                    context.completeTransition(false); return
                }
                to.view.frame = bounds
                to.view.transform = .identity
                to.view.alpha = 1
                to.view.isOpaque = true
                to.view.layer.cornerRadius = 0
                container.addSubview(to.view)
                to.view.layoutIfNeeded()

                guard !reduceMotion,
                      let snapshot = to.view.snapshotView(afterScreenUpdates: false) else {
                    to.view.alpha = 0
                    UIView.animate(withDuration: duration) { to.view.alpha = 1 }
                    completion: { _ in
                        if context.transitionWasCancelled { to.view.removeFromSuperview() }
                        context.completeTransition(!context.transitionWasCancelled)
                    }
                    return
                }
                // 裁切窗从胶囊位展开,快照静止只被裁切窗揭示,不形变。
                let clip = UIView(frame: capsule)
                clip.backgroundColor = to.view.backgroundColor
                clip.clipsToBounds = true
                snapshot.frame = CGRect(x: -capsule.minX, y: -capsule.minY,
                                        width: bounds.width, height: bounds.height)
                clip.addSubview(snapshot)
                container.addSubview(clip)
                to.view.alpha = 0
                animateCornerRadius(clip, from: 27, to: 0, duration: duration)
                var finished = false
                let finish = {
                    guard !finished else { return }
                    finished = true
                    clip.removeFromSuperview()
                    to.view.alpha = 1
                    if context.transitionWasCancelled { to.view.removeFromSuperview() }
                    context.completeTransition(!context.transitionWasCancelled)
                }
                if capsule.width < 100 {
                    let long = longCapsule(for: capsule, in: bounds)
                    UIView.animateKeyframes(withDuration: duration, delay: 0,
                                            options: [.calculationModeCubic], animations: {
                        UIView.addKeyframe(withRelativeStartTime: 0,
                                           relativeDuration: 0.38) {
                            clip.frame = long
                            snapshot.frame = CGRect(x: -long.minX, y: -long.minY,
                                                    width: bounds.width, height: bounds.height)
                        }
                        UIView.addKeyframe(withRelativeStartTime: 0.38,
                                           relativeDuration: 0.62) {
                            clip.frame = bounds
                            snapshot.frame = bounds
                        }
                    }, completion: { _ in finish() })
                } else {
                    UIView.animate(withDuration: duration, delay: 0,
                                   usingSpringWithDamping: 0.88, initialSpringVelocity: 0.4,
                                   options: [.curveEaseOut], animations: {
                        clip.frame = bounds
                        snapshot.frame = bounds
                    }, completion: { _ in finish() })
                }
                // 看门狗:回前台转场中动画可能被系统吞掉、completion
                // 永不回调,to.view 一直 alpha=0 只剩空白裁切窗=白屏。
                DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.35) {
                    finish()
                }
            } else {
                guard let from = context.viewController(forKey: .from),
                      let to = context.viewController(forKey: .to) else {
                    context.completeTransition(false); return
                }
                // 关键修复:全屏呈现后底层页已被移出层级,收起时必须先
                // 加回容器垫在播放器下面,否则缩小时背后是黑底矩形。
                to.view.frame = bounds
                to.view.transform = .identity
                to.view.alpha = 1
                container.addSubview(to.view)
                container.bringSubviewToFront(from.view)
                from.view.frame = bounds
                from.view.transform = .identity
                from.view.alpha = 1
                from.view.layer.cornerRadius = 0
                from.view.layoutIfNeeded()

                guard !reduceMotion,
                      let snapshot = from.view.snapshotView(afterScreenUpdates: false) else {
                    UIView.animate(withDuration: duration) { from.view.alpha = 0 }
                    completion: { _ in
                        from.view.alpha = 1
                        if context.transitionWasCancelled { to.view.removeFromSuperview() }
                        context.completeTransition(!context.transitionWasCancelled)
                    }
                    return
                }
                let clip = UIView(frame: bounds)
                clip.backgroundColor = from.view.backgroundColor
                clip.clipsToBounds = true
                snapshot.frame = bounds
                clip.addSubview(snapshot)
                container.addSubview(clip)
                from.view.alpha = 0
                animateCornerRadius(clip, from: 0,
                                    to: min(27, capsule.height / 2), duration: duration)
                let dismissDone: (Bool) -> Void = { _ in
                    clip.removeFromSuperview()
                    from.view.alpha = 1
                    // 取消收起时把垫底的 to.view 撤出容器,否则它会
                    // 留在播放器下面挡触摸/重复出现在层级里。
                    if context.transitionWasCancelled { to.view.removeFromSuperview() }
                    context.completeTransition(!context.transitionWasCancelled)
                }
                if capsule.width < 100 {
                    // 先缩成长胶囊,再缩短回 Chat 唱片原位。
                    let long = longCapsule(for: capsule, in: bounds)
                    UIView.animateKeyframes(withDuration: duration, delay: 0,
                                            options: [.calculationModeCubic], animations: {
                        UIView.addKeyframe(withRelativeStartTime: 0,
                                           relativeDuration: 0.58) {
                            clip.frame = long
                            snapshot.frame = CGRect(x: -long.minX, y: -long.minY,
                                                    width: bounds.width, height: bounds.height)
                        }
                        UIView.addKeyframe(withRelativeStartTime: 0.58,
                                           relativeDuration: 0.42) {
                            clip.frame = capsule
                            snapshot.frame = CGRect(x: -capsule.minX, y: -capsule.minY,
                                                    width: bounds.width, height: bounds.height)
                        }
                    }, completion: dismissDone)
                } else {
                    UIView.animate(withDuration: duration, delay: 0,
                                   usingSpringWithDamping: 0.90, initialSpringVelocity: 0.3,
                                   options: [.curveEaseInOut], animations: {
                        clip.frame = capsule
                        snapshot.frame = CGRect(x: -capsule.minX, y: -capsule.minY,
                                                width: bounds.width, height: bounds.height)
                    }, completion: dismissDone)
                }
                // 最后 25% 才淡出,把胶囊位交接给真实顶部胶囊,不全程重影。
                UIView.animate(withDuration: duration * 0.25,
                               delay: duration * 0.75, options: [.curveEaseOut]) {
                    clip.alpha = 0
                }
            }
        }
    }
}
