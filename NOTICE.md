# IDIconStudio 改版说明

- 版本 1.0 (build434),Bundle ID com.bsngss.JW1。
- UI/特效按 DawnUI 组件模式原生实现(tide-progress 开屏、gooey 弹性、
  prompt-composer 输入栏、streaming-answer 流式等)。
  DawnUI: Copyright 2026 清晨方白晓 (Fang Baixiao in the morning),
  PolyForm-Noncommercial-1.0.0,仅非商业使用;商业使用需作者许可。
- 隧道:自有隧道已删;NetworkHub/ 下为紫序 LilaShift
  (fafa888uk/LilaShift-3.0)Network Hub 源码,GPL-3.0-only,
  sing-box GPL-3.0-or-later(附加命名条件)。分发 IPA 给第三方时
  须按 GPL-3.0 提供对应源码并保留声明。
- 本地 Linux 包不含隧道扩展;完整版需 macOS 云编译
  (.github/workflows/networkhub-ipa.yml 草案),企业/p12 签名。
- 主题色保留(默认酷安绿,九色可换)+深色/浅色/跟随系统;
  换背景图/液态玻璃调节/涂鸦主题/隐藏底栏文字已删。

- 音乐播放器(build421 起):Coda(Wow-CaiCai/Coda)原生 SwiftUI 界面与
  功能一比一嵌入(顶部/Chat 入口打开),AGPL-3.0-or-later。
  本应用分发时须按 AGPL-3.0 提供对应完整源码并保留版权与许可证声明;
  Coda 许可证全文随包(LICENSE)并在源码包内附 Coda 源码。
  DawnUI 外壳动画(gooey 打开/关闭)与 Coda 界面本身无关。
