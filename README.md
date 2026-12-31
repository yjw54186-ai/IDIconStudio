# IDIconStudio


<p align="center">
  <strong>iOS 图标包工具 · ID 库 · 图标一键匹配 · AI 助手 · 音乐播放器 · 网络中心</strong>
</p>

<p align="center">
  <a href="https://github.com/yjw54186-ai/IDIconStudio/releases/latest">
    <img src="https://img.shields.io/badge/%E4%B8%8B%E8%BD%BD-IPA-brightgreen?style=for-the-badge" alt="下载 IPA">
  </a>
  <a href="https://github.com/yjw54186-ai/IDIconStudio/releases">
    <img src="https://img.shields.io/badge/%E5%8E%86%E5%8F%B2%E7%89%88%E6%9C%AC-Releases-blue?style=for-the-badge" alt="历史版本">
  </a>
</p>

> 点上面的「下载 IPA」按钮，进入最新版发布页，下载 `idstudio-unsigned.ipa` 即可。  
> 这是**未签名 IPA**，下载后需要用自己的证书签名再安装，方法见下方。

## 这是什么

IDIconStudio 是一款 iOS 工具应用，把图标包制作、应用 ID 查询、AI 对话、音乐播放和网络工具放在同一个 App 里：

- **ID 库**：按地区浏览、搜索、导入应用，查看 Bundle ID 和官方图标
- **图标包**：图标包列表、自动/手动匹配、桌面预览、壁纸库、导出 ZIP
- **AI 助手**：豆包、DeepSeek、Kimi、Gemini、ChatGPT、Muse 六家 AI 对话，支持附件、代码块运行、历史记录
- **音乐播放器**：多平台搜歌播放、歌词、专辑封面样式、灵动岛实时活动
- **网络中心**：订阅与节点管理、分流规则、网络诊断
- **软件源与签名安装**：添加软件源下载应用，用自己的证书签名安装
- **在线更新**：在 App 内检查 GitHub 新版并下载

## 下载

| 方式 | 链接 |
| --- | --- |
| 最新版 IPA | [Releases 最新版](https://github.com/yjw54186-ai/IDIconStudio/releases/latest) |
| 全部历史版本 | [Releases 列表](https://github.com/yjw54186-ai/IDIconStudio/releases) |

在发布页的 **Assets**（附件）里点 `idstudio-unsigned.ipa` 下载。

## 安装说明（重要）

下载的是**未签名 IPA**，不能直接安装，必须先签名。任选一种方式：

### 方式一：证书签名（推荐，功能最全）

用自己的 p12 证书 + 描述文件，在全能签、爱思助手等工具里签名后安装。  
带网络隧道（PacketTunnel）等完整功能需要证书包含相应权限。

### 方式二：Apple ID 自签

用 AltStore、SideStore 或爱思助手，登录自己的 Apple ID 签名安装。  
自签版部分需要特殊权限的功能可能不可用，且一般 7 天需要续签。

### 方式三：App 内签名安装

已装旧版的用户，可以在 App 内「软件源 / 签名安装」里导入自己的证书，对下载的新版 IPA 签名安装；也可以用「我的 → 在线更新」检查新版。

> 签名和安装的具体步骤以你使用的签名工具为准。请只使用自己的证书，不要把证书文件发给别人。

## 常见问题

**搜不到 / 下载不了？**  
本仓库为私密仓库，打开 [Releases](https://github.com/yjw54186-ai/IDIconStudio/releases) 页面下载需要登录有权限的 GitHub 账号。

**安装后打不开 / 闪退？**  
多半是签名证书权限不足或证书已过期，换证书重新签名安装。

**怎么更新？**  
下载新版 IPA 重新签名覆盖安装，或在 App 内使用「在线更新」。

## 源码与许可

本仓库为 IDIconStudio 源码，云编译产物为未签名 IPA。  
其中包含的第三方开源组件及其许可证见 [NOTICE.md](NOTICE.md)，使用和分发请遵守各自许可证。
