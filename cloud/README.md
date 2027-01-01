# IDIconStudio 云编译说明

完整版走 GitHub Actions macOS runner 编译,产物为**未签名 IPA**
(`idstudio-unsigned.ipa`),下载回本地用自己的证书签名安装(证书不进 CI)。

**现状口径**:网络中心(Network Hub)已删除,工程里**没有 PacketTunnel
隧道扩展 target**,workflow 也不装 Go、不编 xcframework。工程只有两个
target:主 App + LiveActivity(灵动岛)扩展。主界面为全屏 WKWebView 跑
网页界面(`src/webui/` 整目录以 folder reference 随包);原生壳保留
ObjC unity 逻辑层 + 七个 AI(Muse/豆包/DeepSeek/Kimi/Gemini/ChatGPT/
千问)后台 WKWebView + 文件/权限。仓库根目录下若仍有 `NetworkHub/`
源码目录,只是历史遗留,`cloud/project.yml` 与 workflow 均不引用它,
不进 IPA。

## 文件

| 文件 | 作用 |
|---|---|
| `cloud/project.yml` | XcodeGen 工程规格:主 App `ContainerExporter` + `IDPlayerLiveActivity` 扩展两个 target |
| `cloud/IDCodaBridge.swift` | Coda 播放器宿主桥(入口呈现播放器内页) |
| `cloud/IDDawnPlayer.swift` | 播放器内页,**不在主 target 内**,由 workflow 注入 CodaCore 模块(见下) |
| `cloud/IDAvatarBridge.swift` | 自定义头像原生桥（另含旧证书数据启动清理） |
| `cloud/IDLiveActivityManager.swift` | 灵动岛实时活动管理(主 App 侧) |
| `cloud/LiveActivity/` | LiveActivity 扩展源码与 Info.plist |
| `cloud/decode-assets.sh` | 把仓库里 base64 存的二进制资源(`*.b64`)解码还原 |
| `cloud/patch-coda-nowplaying.py` | 给 Coda NowPlaying 打前台灵动岛抑制补丁 |
| `cloud/build-xcframework.sh` | **已停用**(见下),保留文件待推送时决定删除 |
| `.github/workflows/networkhub-ipa.yml` | 云编译 workflow(文件名是历史遗留,workflow 名为 `cloud-ipa`) |

## 工程结构(project.yml)

- **两个 target**:
  - `ContainerExporter`(主 App,Bundle ID `com.bsngss.JW1`):ObjC unity
    (`src/main.m` include `src/modules/*.inc.m`)+ `src/dualchat/*.m`
    (排除 `headers/` Linux 桩头与 `*.js`)+ `ids_store.c` + `ce_kit.c`
    + 上表三个 Swift 桥文件。MRC(`CLANG_ENABLE_OBJC_ARC=NO`,dualchat
    有显式 retain/release)。链接 WebKit / libsqlite3 / Security（仅清理旧证书钥匙串）。
  - `IDPlayerLiveActivity`(app-extension,Bundle ID
    `com.bsngss.JW1.LiveActivity`,embed 进主 App):WidgetKit / SwiftUI /
    ActivityKit。
- **Swift 包依赖**:
  - Coda(Wow-CaiCai/Coda,AGPL-3.0-or-later 播放器):本地路径
    `../CodaPkg`,由 CI 按固定 commit 克隆并生成裁剪版 `Package.swift`
    (仅 iOS `CodaCore`,去 Sparkle/macOS);其 LICENSE 与图片资源随包。
- **资源**:`src/webui`、`src/aiicons`、`src/sysicons` 以 folder
  reference 保留子目录;另有 `builtin-icons.zip`、Assets.xcassets、
  各主题色 App 图标 png、七个 AI 的 `bridge-*.js` 与 `pyrun.js`。
- **Info.plist / entitlements 引用原文件**:不用 XcodeGen 的
  `info:`/`entitlements:` 生成键(会覆盖原文件),改用 `INFOPLIST_FILE`
  / `CODE_SIGN_ENTITLEMENTS` 指向 `src/Info.plist` 与
  `src/app.entitlements`。`app.entitlements` 现为空 dict——已无隧道
  扩展,不需要网络扩展权限。
- 部署目标 iOS 26.0;版本号以 `project.yml` 的 `MARKETING_VERSION` /
  `CURRENT_PROJECT_VERSION` 为准。

## 云编译流程(workflow)

触发:手动 `workflow_dispatch`,或 push 到 `main` 且改动落在 `src/**`、
`cloud/**`、workflow 文件本身。同一时间只跑一个(concurrency 取消
进行中的旧 run)。runner 为 `macos-26`,超时 90 分钟。步骤:

1. Checkout,打印 Xcode / Swift 版本。
2. `cloud/decode-assets.sh` 解码 base64 二进制资源。
3. 克隆 Coda(固定 commit)到 `CodaPkg/`,写入裁剪版 `Package.swift`。
4. 安装 XcodeGen(钉版 2.49.1 官方 zip,`actions/cache` 缓存)。
5. 缓存 SwiftPM 依赖(按 `cloud/project.yml` 哈希失效)。
6. **注入播放器内页**:把 `cloud/IDDawnPlayer.swift` 拷进
   `CodaPkg/Sources/Coda/Features/`,再用
   `cloud/patch-coda-nowplaying.py` 给 Coda 的 NowPlayingManager 打
   前台灵动岛抑制补丁(前台不发布 Now Playing,退后台/锁屏才发布)。
7. `xcodegen generate --spec cloud/project.yml --project cloud` 生成工程。
8. `xcodebuild -resolvePackageDependencies` 解析 Swift 包。
9. `xcodebuild` Release / iphoneos 未签名编译
   (`CODE_SIGNING_ALLOWED=NO`)。
10. 组装并校验 IPA:主 App 产物与可执行文件存在、Bundle ID 为
    `com.bsngss.JW1`、`builtin-icons.zip` 与 `webui/` 在包内;打成
    `build/idstudio-unsigned.ipa` 并打印 SHA-256。
11. 上传 artifact(`idstudio-unsigned`,保留 14 天);成功时发布
    Release(tag `build<版本号>-<时间戳>`,附 IPA)并开一条成功
    issue;失败时开一条带构建日志尾部的 issue,并上传失败日志
    artifact(保留 7 天)。

### Coda 播放器注入步为什么保留

`IDDawnPlayer.swift` 用的是 Coda 内部的播放/登录 API,必须作为
CodaCore 模块的一部分编译,所以它不在主 target 的源码列表里,而是
在 xcodebuild 前由 workflow 拷进克隆下来的 CodaPkg 源码树。主 App 的
`IDCodaBridge.swift` 引用注入后才存在的 `IDDawnPlayerView`,跳过注入
步会直接编译失败。这一步原是旧 `build-xcframework.sh` 的前半段,
网络中心移除后已内联进 workflow 的 "Inject DawnPlayer into CodaCore"
步骤;NowPlaying 补丁同理,缺失会让前台灵动岛抑制静默失效,故注入步
对缺文件直接报错退出,不静默跳过。

### build-xcframework.sh 已停用

该脚本原为 gomobile 把 Go 隧道核心编成 `HubPacketFlow.xcframework`
供 PacketTunnel 扩展使用。网络中心删除后 workflow 不再调用它,也不
再安装 Go;脚本前半段的播放器注入/补丁逻辑已迁入 workflow(见上),
后半段 Go 编译已无用途。文件暂时保留,删除与否等推送时决定。

## 签名与安装

产物是未签名 IPA,证书不进 CI。IPA 已无隧道扩展,自签(Apple ID /
爱思助手等)与企业/p12 证书均可签名安装,不需要带网络扩展权限的
描述文件。包内嵌 LiveActivity 扩展,签名工具需一并签扩展(主流工具
默认会处理)。签名后覆盖安装即可;自签一般 7 天需续签。

## 本地未验证项

本地是 Linux 环境,没有 Xcode 工具链。以下只能以 CI run 结果与真机
实测为准,本文不声称已验证:

- xcodegen 生成工程、Swift 包解析、xcodebuild 编译链接全过程;
- Coda 注入与 NowPlaying 补丁在当前钉版 commit 上是否仍匹配
  (Coda 升版时需复核注入路径与补丁锚点);
- 未签名 IPA 经自签/企业签后的真机安装、灵动岛实时活动、播放器
  与七个 AI 网页桥的实际运行表现。

本地能做的只有源码级检查(如 ObjC unity 的语法检查、YAML 语法、
project.yml 引用路径存在性),不等于编译或真机验证。
