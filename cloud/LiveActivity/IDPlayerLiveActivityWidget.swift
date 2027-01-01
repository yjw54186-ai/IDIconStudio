import ActivityKit
import AppIntents
import SwiftUI
import UIKit
import WidgetKit
@main
struct IDPlayerWidgetBundle: WidgetBundle {
    var body: some Widget { IDPlayerLiveActivity() }
}
// 按用户截图一比一复刻系统播放界面:
// 锁屏卡:毛玻璃大圆角、左封面、标题白粗/歌手灰、右波形、
// 进度条左右时间、星/上一首/暂停/下一首/AirPlay。
// 灵动岛展开:黑底同布局,副标题当前歌词行,右波形取封面主色。
// 紧凑态:左封面右波形(系统 Now Playing 同款)。
// 注:系统 Now Playing 卡由系统按 NowPlayingInfo 自行渲染,
// 与本 Live Activity 可能在锁屏并存——这是系统行为,无法合并;
// 本活动提供真控制按钮与歌词行,系统卡提供系统级控制,取舍保留两者。
struct IDPlayerLiveActivity: Widget {
    @ViewBuilder
    private func cover(_ state: IDPlayerActivityAttributes.ContentState,
                       size: CGFloat, radius: CGFloat) -> some View {
        ZStack {
            if let b64 = state.coverData,
               let data = Data(base64Encoded: b64),
               let ui = UIImage(data: data) {
                Image(uiImage: ui).resizable().scaledToFill()
            } else if let s = state.coverURL, let url = URL(string: s), !s.isEmpty {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        placeholder(size: size)
                    }
                }
            } else {
                placeholder(size: size)
            }
        }
        .frame(width: size, height: size)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: radius))
    }
    private func placeholder(size: CGFloat) -> some View {
        ZStack {
            Color.white.opacity(0.16)
            Image(systemName: "music.note")
                .font(.system(size: size * 0.42))
                .foregroundStyle(Color.white.opacity(0.7))
        }
    }
    // 波形色取封面主色(主 App 提取 "#RRGGBB" 随状态传,
    // 黄封面黄波形);取不到回退 fallback(锁屏系统灰/岛黄)。
    private func waveformColor(
        _ state: IDPlayerActivityAttributes.ContentState,
        fallback: Color) -> Color {
        guard let hex = state.waveformColor, hex.count == 7,
              hex.hasPrefix("#"),
              let value = UInt32(hex.dropFirst(), radix: 16) else {
            return fallback
        }
        return Color(red: Double((value >> 16) & 0xFF) / 255,
                     green: Double((value >> 8) & 0xFF) / 255,
                     blue: Double(value & 0xFF) / 255)
    }
    private func timeText(_ seconds: Double) -> String {
        let s = max(0, Int(seconds.rounded()))
        return "\(s / 60):" + String(format: "%02d", s % 60)
    }
    // 真实进度:timerInterval 由系统逐秒推进,暂停冻结在 pos。
    @ViewBuilder
    private func progress(_ state: IDPlayerActivityAttributes.ContentState) -> some View {
        let dur = max(state.dur ?? 0, 1)
        let pos = min(max(state.pos ?? 0, 0), dur)
        HStack(spacing: 10) {
            Text(timeText(pos))
                .font(.system(size: 13)).monospacedDigit()
                .foregroundStyle(Color.white.opacity(0.75))
            if state.isPlaying {
                let start = Date().addingTimeInterval(-pos)
                ProgressView(timerInterval: start...start.addingTimeInterval(dur),
                             countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                    .progressViewStyle(.linear)
                    .tint(Color.white.opacity(0.85))
            } else {
                ProgressView(value: min(pos / dur, 1))
                    .progressViewStyle(.linear)
                    .tint(Color.white.opacity(0.85))
            }
            Text("-" + timeText(dur - pos))
                .font(.system(size: 13)).monospacedDigit()
                .foregroundStyle(Color.white.opacity(0.75))
        }
    }
    @ViewBuilder
    private func controls(_ state: IDPlayerActivityAttributes.ContentState) -> some View {
        HStack {
            Button(intent: IDPlayerFavoriteIntent()) {
                Image(systemName: state.favorite == true ? "star.fill" : "star")
                    .font(.system(size: 26, weight: .light))
                    .foregroundStyle(Color.white.opacity(0.85))
            }.buttonStyle(.plain)
            .accessibilityLabel(state.favorite == true ? "取消收藏" : "收藏")
            Spacer()
            Button(intent: IDPlayerPrevIntent()) {
                Image(systemName: "backward.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(.white)
            }.buttonStyle(.plain)
            .accessibilityLabel("上一首")
            Spacer()
            Button(intent: IDPlayerToggleIntent()) {
                Image(systemName: state.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(.white)
            }.buttonStyle(.plain)
            .accessibilityLabel(state.isPlaying ? "暂停" : "播放")
            Spacer()
            Button(intent: IDPlayerNextIntent()) {
                Image(systemName: "forward.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(.white)
            }.buttonStyle(.plain)
            .accessibilityLabel("下一首")
            Spacer()
            Button(intent: IDPlayerAirPlayIntent()) {
                Image(systemName: "airplayaudio")
                    .font(.system(size: 24))
                    .foregroundStyle(Color.white.opacity(0.85))
            }.buttonStyle(.plain)
            .accessibilityLabel("AirPlay")
        }
        .padding(.horizontal, 6)
    }
    @ViewBuilder
    private func header(_ state: IDPlayerActivityAttributes.ContentState,
                        subtitle: String, waveformColor: Color) -> some View {
        HStack(spacing: 14) {
            cover(state, size: 64, radius: 12).fixedSize()
            VStack(alignment: .leading, spacing: 3) {
                Text(state.title)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white).lineLimit(1)
                    .truncationMode(.tail)
                Text(subtitle)
                    .font(.system(size: 17))
                    .foregroundStyle(Color.white.opacity(0.55)).lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .layoutPriority(1)
            Spacer(minLength: 8)
            Image(systemName: "waveform")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(waveformColor)
        }
    }
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: IDPlayerActivityAttributes.self) { context in
            // 锁屏卡(截图一):毛玻璃灰、大圆角由系统容器裁切
            VStack(spacing: 16) {
                header(context.state, subtitle: context.state.artist,
                       waveformColor: waveformColor(
                           context.state,
                           fallback: Color.white.opacity(0.55)))
                progress(context.state)
                controls(context.state)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .activityBackgroundTint(Color(white: 0.32).opacity(0.55))
            .activitySystemActionForegroundColor(.white)
            .widgetURL(URL(string: "idstudio://player"))
        } dynamicIsland: { context in
            DynamicIsland {
                // 展开态(截图二):黑底,副标题歌词行,右波形封面主色
                DynamicIslandExpandedRegion(.leading) {
                    Link(destination: URL(string: "idstudio://player")!) {
                        cover(context.state, size: 64, radius: 14)
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(context.state.title)
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(.white).lineLimit(1)
                        Text(context.state.lyric?.isEmpty == false
                             ? context.state.lyric! : context.state.artist)
                            .font(.system(size: 16))
                            .foregroundStyle(Color.white.opacity(0.55)).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Image(systemName: "waveform")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(waveformColor(
                            context.state,
                            fallback: Color(red: 1, green: 0.72, blue: 0.1)))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 14) {
                        progress(context.state)
                        controls(context.state)
                    }
                    .padding(.horizontal, 8)
                    .padding(.top, 6)
                }
            } compactLeading: {
                Link(destination: URL(string: "idstudio://player")!) {
                    cover(context.state, size: 24, radius: 6)
                }
            } compactTrailing: {
                Link(destination: URL(string: "idstudio://player")!) {
                    Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(waveformColor(
                            context.state,
                            fallback: Color(red: 1, green: 0.72, blue: 0.1)))
                }
            } minimal: {
                Link(destination: URL(string: "idstudio://player")!) {
                    cover(context.state, size: 24, radius: 6)
                }
            }
            .widgetURL(URL(string: "idstudio://player"))
        }
        .contentMarginsDisabled()
    }
}
