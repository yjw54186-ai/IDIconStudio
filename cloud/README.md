# IDIconStudio 云编译完整版(含 Network Hub 隧道扩展)

本地 Linux 包不含隧道扩展;完整版走 GitHub Actions macOS runner 编译,
产物为**未签名 IPA**,下载回本地用企业/p12 重签(证书不进 CI)。

**架构(用户拍板)**:浏览器界面 + 最小原生壳。主 App 全屏 WKWebView 跑
DawnUI 网页界面(`src/webui/` 整目录以 folder reference 随包,保留
`webui/` 子目录);原生壳保留 ObjC unity 逻辑层 + 六 AI 后台 WKWebView +
文件/权限;隧道扩展不变。注:`src/webui/` 随本地 build397 落地,
推送云编译前必须存在,否则 xcodegen 生成工程会因路径缺失失败。
Network Hub 面板入口在新架构下应由网页界面经 JS→原生桥调用
`IDNetworkHubBridge.present`;`IDHubEntry.m` 的占位面板挂载届时可删。

## 文件

| 文件 | 作用 |
|---|---|
| `cloud/project.yml` | XcodeGen 工程规格:主 App + PacketTunnel 扩展两个 target |
| `cloud/build-xcframework.sh` | gomobile 把 Go 隧道核心编成 `HubPacketFlow.xcframework` |
| `cloud/IDNetworkHubBridge.swift` | 最小 SwiftUI 面板(订阅/节点/开关)+ ObjC 入口 `IDNetworkHubBridge.present` |
| `cloud/IDHubEntry.m` | 入口挂载(临时方案,见下) |
| `.github/workflows/networkhub-ipa.yml` | macos-26 上全流程:Go → xcframework → XcodeGen → xcodebuild 未签名 → 组装校验 IPA → 上传 artifact |

## 关键设计决策

- **Bundle ID**:主 App `com.bsngss.JW1`,扩展 `com.bsngss.JW1.PacketTunnel`
  (与上游主/扩展关系一致:主 + `.PacketTunnel`;旧草案写的 `.tunnel` 已弃)。
  扩展 product 名沿用上游 `LilaShiftPacketTunnel.appex`。
- **App Group:不需要,也没有加。** 核对结果:`src/app.entitlements` 与
  `NetworkHub/NetworkHubPacketTunnel/PacketTunnel.entitlements` 都只有
  `com.apple.developer.networking.networkextension`(主 App 多一个
  `allow-vpn`),无 app group;NetworkHub 代码也不用共享容器——隧道配置经
  `startTunnel` options 的 `LilaShift.configuration` 传给扩展,节点数据只存
  主 App。加 app group 反而要求描述文件带该权限,故不加。重签时两个
  entitlements 原样套用即可。
- **Info.plist / entitlements 引用原文件**:project.yml 不用 XcodeGen 的
  `info:`/`entitlements:` 生成键(会覆盖原文件),改用 `INFOPLIST_FILE` /
  `CODE_SIGN_ENTITLEMENTS` 设置指向 `src/` 与 `NetworkHub/` 下的原文件。
- **主 App 编译口径与本地 build.sh 对齐**:ObjC unity(`src/main.m` include
  modules)+ `src/dualchat/DA*.m` + `ids_store.c` + `ce_kit.c`;MRC
  (`CLANG_ENABLE_OBJC_ARC=NO`,dualchat 有显式 retain/release);
  `src/dualchat/headers/` 是 Linux 交叉编译的 SDK 桩,真 SDK 下已排除;
  链接 NetworkExtension / WebKit / libsqlite3。资源清单与 build.sh 组装
  一致(aiicons/sysicons 用 folder reference 保留子目录),另随包带
  GPL-3.0 与第三方声明。
- **Go 核心**:Go 1.26.11(上游钉版)、SagerNet gomobile v0.1.13
  (go.mod 亦钉此版)、构建标签与上游一致;只编真机 slice(产物给真机
  重签,不需要模拟器 slice,省 CI 时间;上游编 ios+iossimulator)。
- **NetworkHubCore** 以本地 Swift Package 依赖接入,其唯一外部依赖
  Yams 6.2.2 由 CI 联网解析。

## AppLayer 裁剪(如实标注)

`NetworkHub/AppLayer/` 整层**未进工程**:它依赖紫序宿主类型
(`SharedNetworkInbox`、金库、本地化、快捷指令等 GestaltX 类型),
idstudio 里没有对应物。替代为最小面板 `IDNetworkHubBridge.swift`,
只复用 NetworkHubCore 公开 API(`HubSubscriptionParser`、
`HubTunnelConfiguration.make`),功能:订阅链接导入/刷新、粘贴导入、
节点列表单选、规则/全局/直连三模式、连接/断开、状态显示。
已裁剪:金库加密存储(**当前节点与订阅链接明文存 UserDefaults**,
含节点凭据,后续应迁 Keychain)、流量统计、延迟测速、DNS/诊断页、
自定义规则编辑、自动选线、配额提醒、手动节点编辑。

## 入口挂载(临时方案)

任务约束不改 `src/modules` 现有代码,而占位面板
(`19-networkhub.inc.m`)没有可点击入口。`IDHubEntry.m` 在云编译版里
给占位面板 hero 区叠一个「打开 ›」按钮,点击打开 Swift 面板。
待允许改 modules 时删掉该文件、在 `vpnBuildInto` 里加一行调用
`IDNetworkHubBridge.present` 即可。本地 Linux 包不含此文件,行为不变。

## 本地已验证 / 未验证

已验证(本地 Linux):workflow 与 project.yml 的 YAML 语法、project.yml
引用的全部路径存在、entitlements 一致性(见上)、`build-xcframework.sh`
bash 语法、种子数据一致性脚本。
**未验证**(本地无 Xcode/Go 工具链):gomobile bind、xcodegen 生成、
xcodebuild 编译链接、Swift 面板编译、真机隧道连通。首次 CI 运行即
第一次真验证,失败日志会作为 artifact 上传。

## 预计卡点(按可能性排序)

1. **ObjC unity 在真 SDK 下的编译**:main.m 是为无 SDK 头文件环境写的
   (自带 typedef/宏如 `NULL`、`O_*`),真 SDK 下若有隐式声明或宏冲突
   会报错;已加 `-Wno-error=implicit-function-declaration` 兜底,但
   类型冲突类错误只能看首次 CI 日志逐个修(修法在 cloud 层加
   `OTHER_CFLAGS`/前缀,不动 modules)。
2. **macos-26 runner 的 Xcode 版本**:需带 iOS 26 SDK;若默认 Xcode
   较旧,需在 workflow 里 `xcode-select` 切到最新版(日志第一步会打印)。
3. **gomobile bind 耗时与内存**:sing-box 全量编译可能 10–25 分钟,
   timeout 已设 60 分钟;macOS runner 分钟按 10 倍计费(私有仓库)。
4. **重签侧**:描述文件须同时覆盖主 App 与扩展两个 bundle id 且带
   Network Extension(packet-tunnel-provider)权限;企业签通常可,
   个人免费签不行。未签名 IPA 本身不含 entitlements 嵌入,靠重签工具
   按两个 entitlements 文件套用——工具若只套主 App,扩展起不来。
5. **Swift 面板与 NetworkHubCore API 的细微不合**(如并发标注):
   已按源码签名核对,仍属未编译验证。

## 需要用户授权的步骤

1. 连接 GitHub 账号(当前未授权,本次未推送任何内容)。
2. 新建**私有**仓库并把本目录推上去(已加 `.gitignore` 排除本地
   build 产物、生成的 xcodeproj 与 xcframework)。
3. 确认 Actions 可用及 macOS 分钟消耗(私有仓库 macOS 按 10 倍计;
   免费额度内约可跑数次,超额按量付费),然后手动触发
   `networkhub-ipa` workflow。
4. 下载 artifact 未签名 IPA,本地企业/p12 重签安装验证隧道。
