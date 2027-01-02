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

- 音乐播放器:自有插件宿主(cloud/IDMusic*.swift),按插件源
  index.json 与插件格式 1 加载第三方音乐插件,插件版权归各作者。

- AI茶话会群聊引擎以 lorecraft group.js 为底适配重写
  (https://github.com/tomaswade596-boop/lorecraft),MIT License,
  Copyright (c) 2026 lorecraft 作者。导演选人/依次发言/群记忆
  总结结构源自该项目,桥接与在线判定为本项目适配。
