// SPDX-License-Identifier: GPL-3.0-only
// 网络中心:紫序 LilaShift NetworkHub 原版全量呈现,DawnUI 设计关闭钮。
// 旧最小面板(IDHubModel 等)已删,逻辑全走 AppLayer 原版资料库。
import Foundation
import SwiftUI
import UIKit

@objc(IDNetworkHubBridge)
public final class IDNetworkHubBridge: NSObject {
    // 网页旧订阅页添加/更新时触发:把 ce.sub.urls 旧库链接导入
    // 原生资料库真解析(见 NetworkHubModel.migrateWebSubscriptions)。
    @MainActor private static var importModel: NetworkHubModel?
    @objc public static func importWebSubscriptions() {
        Task { @MainActor in
            if importModel == nil { importModel = NetworkHubModel() }
            importModel?.importWebSubscriptions()
        }
    }
    @objc public static func present() {
        Task { @MainActor in
            guard let top = topViewController() else { return }
            // 已打开/转场中不叠弹(网络中心上面又盖了导入 sheet 时 top
            // 不是它本身,要沿呈现链查);onClose 弱引用 top,避免
            // host→rootView 闭包→top→presentedViewController→host 强引用环。
            var chain: UIViewController? = top
            while let vc = chain {
                if vc is UIHostingController<IDNetworkCenterRoot> { return }
                chain = vc.presentingViewController
            }
            guard !top.isBeingPresented, !top.isBeingDismissed else { return }
            let host = UIHostingController(rootView: IDNetworkCenterRoot(onClose: { [weak top] in top?.dismiss(animated: true) }))
            host.modalPresentationStyle = .pageSheet // build421 全局圆角:卡片呈现顶部圆角,不整屏矩形滑入
            if let sheet = host.sheetPresentationController {
                sheet.detents = [.large()]
                sheet.preferredCornerRadius = 28
                sheet.prefersGrabberVisible = true
            }
            top.present(host, animated: true)
        }
    }
    @MainActor private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        var top = scenes.flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}

// 网络中心根:紫序原版 NetworkHubProtectedRoot 全量(概览/VPN/订阅/节点/导入/
// 服务检测/IP/DNS/日志/备份/带宽/锁定),DawnUI 设计关闭钮。
struct IDNetworkCenterRoot: View {
    let onClose: () -> Void
    var body: some View {
        ZStack(alignment: .topTrailing) {
            NetworkHubProtectedRoot(showsCatalog: false)
            Button(action: onClose) {
                Image(systemName: "xmark").font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.primary)
                    .frame(width: 32, height: 32)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(DawnPressStyle())
            .padding(.trailing, 16).padding(.top, 8)
            .accessibilityLabel("关闭网络中心")
        }
    }
}
