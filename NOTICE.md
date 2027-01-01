# IDIconStudio 改版说明

- 版本 1.0,Bundle ID com.bsngss.JW1。
- UI/特效按 DawnUI 组件模式原生实现(tide-progress 开屏、gooey 弹性、
  prompt-composer 输入栏、streaming-answer 流式等)。
  Required Notice: Copyright 2026 清晨方白晓 (Fang Baixiao in the morning)
  DawnUI is licensed under the PolyForm Noncommercial License 1.0.0
  <https://polyformproject.org/licenses/noncommercial/1.0.0>
  Any commercial use needs the author's permission first.
  仅非商业使用;商业使用需作者许可。
- 网络中心已移除:NetworkHub/ 源码保留在仓库中,但不进主 App 包,
  IPA 不含隧道扩展。NetworkHub/ 源码源自 LilaShift
  (fafa888uk/LilaShift-3.0),GPL-3.0;GPL 文本在
  NetworkHub/GPL-3.0.txt,第三方声明见 NetworkHub/THIRD_PARTY_NOTICES.md。
- 主题色保留(默认酷安绿,九色可换)+深色/浅色/跟随系统;
  换背景图/液态玻璃调节/涂鸦主题/隐藏底栏文字已删。

- 音乐播放器(build421 起):Coda(Wow-CaiCai/Coda)原生 SwiftUI 界面与
  功能一比一嵌入(顶部/Chat 入口打开),AGPL-3.0-or-later。
  本应用分发时须按 AGPL-3.0 提供对应完整源码并保留版权与许可证声明;
  CI 按固定 commit 1e8deb626ff2b2d270bd967a2a9e1c8f674b8c4c 克隆
  Coda 公开仓库,本仓库注入文件 cloud/IDDawnPlayer.swift 在仓内,
  Coda LICENSE 随包(包根 LICENSE)。
  DawnUI 外壳动画(gooey 打开/关闭)与 Coda 界面本身无关。
