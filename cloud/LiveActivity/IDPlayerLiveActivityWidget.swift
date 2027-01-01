import ActivityKit
import SwiftUI
import WidgetKit
@main
struct IDPlayerWidgetBundle: WidgetBundle {
    var body: some Widget { IDPlayerLiveActivity() }
}
struct IDPlayerLiveActivity: Widget {
    // 专辑封面(compact 右侧/minimal):有封面 URL 显示封面原图,
    // 无封面/加载失败回退音符;暂停时封面加暂停角标,不换掉封面。
    // 整个视图被外层 Link 包裹,点封面即 idstudio://player 跳转。
    @ViewBuilder
    private func coverView(_ state: IDPlayerActivityAttributes.ContentState) -> some View {
        ZStack {
            if let s = state.coverURL, let url = URL(string: s), !s.isEmpty {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Image(systemName: "music.note")
                    }
                }
            } else {
                Image(systemName: "music.note")
            }
            if !state.isPlaying {
                Image(systemName: "pause.fill")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(radius: 2)
            }
        }
        .frame(width: 24, height: 24)
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: IDPlayerActivityAttributes.self) { context in
            // build433 锁屏白卡最小化(用户:白卡丑/不要,只留灵动岛点按跳转):
            // ActivityKit 没有"只上灵动岛、不上锁屏"的开关:活动存活期间
            // 锁屏(.medium)呈现必出,唯一真隐藏是 end 活动,那会连灵动岛
            // 一起没;.transient 也不行——锁屏/收起展开/离开 App 即自动结束,
            // 同样保不住常驻岛。故只能把锁屏呈现压到最小:
            // 1) activityBackgroundTint(.clear):去掉默认实心白(浅色)/黑(深色)
            //    底,系统容器只剩近透明的材质模糊,不再是一整块白卡;
            // 2) 内容只剩一颗自绘深色半透明小胶囊(小图标+歌名/歌手,按内容
            //    收缩、单行截断),不撑满整宽,视觉上接近"没有卡";
            // 3) contentMarginsDisabled 去掉系统默认内边距,高度由胶囊决定。
            // supplementalActivityFamilies([.small]) 故意不加:.small 是
            // Apple Watch 智能叠放/CarPlay 的附加尺寸(iOS 18+,本工程目标
            // iOS 26 可用),.medium 才是 iPhone 锁屏;该修饰符是"追加支持
            // 的尺寸",删不掉 .medium,对隐藏锁屏卡毫无帮助,反而会把手表端
            // 原本的 compact 回退换成这份锁屏内容。属性里没有主题色/封面,
            // 故用中性深色材质,不臆造 accent。
            HStack(spacing: 8) {
                Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 1) {
                    Text(context.state.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    if !context.state.artist.isEmpty {
                        Text(context.state.artist)
                            .font(.system(size: 11))
                            .foregroundStyle(Color.white.opacity(0.65))
                            .lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.black.opacity(0.38), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
            .activityBackgroundTint(.clear)
            .activitySystemActionForegroundColor(.white)
            .widgetURL(URL(string: "idstudio://player"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Link(destination: URL(string: "idstudio://player")!) {
                        Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    // 展开态必须用 Link:外层 widgetURL 只覆盖锁屏/compact/
                    // minimal,展开区点按不走 widgetURL(此前点展开岛无跳转)。
                    Link(destination: URL(string: "idstudio://player")!) {
                        VStack(spacing: 2) {
                            Text(context.state.title).font(.headline).lineLimit(1)
                            Text(context.state.artist).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Link(destination: URL(string: "idstudio://player")!) {
                        Image(systemName: "chevron.right")
                    }
                }
            } compactLeading: {
                // compact/minimal 除外层 widgetURL 外再包 Link:双保险,
                // 系统认哪条走哪条。右侧/minimal 是专辑封面(用户截图
                // 红圈即封面),不许用 waveform 等图标替换封面。
                Link(destination: URL(string: "idstudio://player")!) {
                    Image(systemName: "music.note")
                }
            } compactTrailing: {
                Link(destination: URL(string: "idstudio://player")!) {
                    coverView(context.state)
                }
            } minimal: {
                Link(destination: URL(string: "idstudio://player")!) {
                    coverView(context.state)
                }
            }
            .widgetURL(URL(string: "idstudio://player"))
        }
        // 去系统默认内容边距:锁屏卡高度只由小胶囊决定,不再被默认
        // padding 撑高(灵动岛各呈现不受此影响)。
        .contentMarginsDisabled()
    }
}
