# AntigravityRemote

一个面向 **TrollStore（巨魔）/ iOS 15.0+** 的 Antigravity 远程客户端：WKWebView 封装官方 Web 面板，并内置 **局域网直连 / 中转** 双通道自动故障转移、Bonjour 服务发现与未签名 IPA 的 GitHub Actions 自动构建。

> 本项目刻意避开一切 iOS 16 / 17 专属 API，保证在最新 Xcode 工具链上依旧能编译出 iOS 15 可用的产物。

---

## 功能

| 模块 | 能力 |
|---|---|
| WebView | 官方 Web 面板、Cookie 持久化（WKWebsiteDataStore.default）、下拉刷新、前进/后退手势、进度条、沉浸模式、桌面 UA 开关、一键清缓存/清 Cookie |
| 证书 | 局域网自签名 HTTPS 信任开关（URLSession + WKWebView 双通道 didReceive challenge） |
| 网页兼容 | target=_blank 在当前 WebView 打开、JS alert / confirm / prompt 原生弹窗、渲染进程崩溃自动重载 |
| 双通道 | 智能 / 仅局域网 / 仅中转 三种模式；NWPathMonitor 监听 Wi-Fi / 蜂窝 / 断网；蜂窝直连中转；局域网 2s 低超时探测（HTTP 100~499 视为可达并记录 RTT）；10/15/30/60s 定时探测 |
| 状态栏 | LAN 绿 / RELAY 蓝 / OFFLINE 红 徽标 + 延迟 ms + 一键模式/主机切换菜单 |
| 底部工具栏 | 后退、前进、主页、刷新/停止、沉浸模式 |
| 发现 | Bonjour 扫描 _antigravity._tcp / _http._tcp / _https._tcp，inet_ntop 解析 IPv4 优先、非 link-local IPv6 兜底，TXT 记录解析，Antigravity 服务置顶 |
| 配置 | 多主机 ServerProfile 持久化到 UserDefaults，支持名称 / 局域网地址 / 中转地址 / 健康路径 / 自签信任 / 桌面 UA |
| CI | XcodeGen 生成工程 + GitHub Actions 无签名 Release 构建 + IPA 打包 + 产物上传 + tag 自动 Release |

---

## 兼容性策略（关键）

为了在 CI 上稳定编译 iOS 15 目标，代码中禁止出现下列 API：

| 禁用 | 替代 |
|---|---|
| NavigationStack / NavigationSplitView | NavigationView + navigationViewStyle(.stack) |
| Grid / GridRow | HStack / VStack / List |
| ShareLink | UIActivityViewController（本版未使用） |
| presentationDetents | sheet + 固定高度视图 |
| @Observable / @Bindable | ObservableObject + @Published + @StateObject |
| onChange(of:) 双参数闭包 | onChange(of:) 单参数闭包 |
| foregroundStyle(...) | foregroundColor(...) |
| refreshable { } | UIRefreshControl |
| StoreKit 2 | 不涉及内购 |

另：本工程 GENERATE_INFOPLIST_FILE = NO，Info.plist 手写并包含 ATS、局域网权限与 Bonjour 服务声明。

---

## 目录结构

~~~
AntigravityRemote/
├── project.yml                      # XcodeGen 工程定义（iOS 15 / arm64 / 关闭签名）
├── .gitignore
├── .github/
│   └── workflows/
│       └── build-ipa.yml            # 未签名 IPA 构建与发布
├── README.md
└── AntigravityRemote/
    ├── Info.plist                   # ATS / NSLocalNetworkUsageDescription / NSBonjourServices
    ├── Assets.xcassets/
    │   ├── Contents.json
    │   ├── AccentColor.colorset/Contents.json
    │   ├── AppIcon.appiconset/Contents.json
    │   └── LaunchBackground.colorset/Contents.json
    ├── App/
    │   └── AntigravityRemoteApp.swift
    ├── Models/
    │   ├── ConnectionMode.swift       # ConnectionMode / Channel
    │   ├── ServerProfile.swift        # 主机配置 + URL 组装
    │   └── DiscoveredService.swift    # Bonjour 结果模型
    ├── Services/
    │   ├── ProbeService.swift         # 2s 低超时健康探测 + 自签信任 + RTT
    │   ├── ConnectionManager.swift    # 双通道状态机 + NWPathMonitor + 持久化
    │   ├── BonjourScanner.swift       # NetServiceBrowser + inet_ntop 解析
    │   └── WebViewStore.swift         # WKWebView 封装 + 代理/弹窗/清理
    └── Views/
        ├── RootView.swift
        ├── StatusBarView.swift
        ├── BottomToolbar.swift
        ├── WebPanelView.swift
        ├── SettingsView.swift
        ├── ServerEditView.swift
        ├── DiscoveryView.swift
        └── Components.swift
~~~

---

## 本地构建（macOS）

~~~bash
brew install xcodegen
cd AntigravityRemote
xcodegen generate
open AntigravityRemote.xcodeproj
~~~

无签名命令行构建：

~~~bash
xcodebuild \
  -project AntigravityRemote.xcodeproj \
  -scheme AntigravityRemote \
  -configuration Release \
  -sdk iphoneos \
  -destination "generic/platform=iOS" \
  -derivedDataPath build \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO AD_HOC_CODE_SIGNING_ALLOWED=NO \
  build
~~~

打包 IPA：

~~~bash
APP=build/Build/Products/Release-iphoneos/AntigravityRemote.app
rm -rf Payload && mkdir Payload
cp -R "$APP" Payload/
zip -qry AntigravityRemote-iOS15-TrollStore-Unsigned.ipa Payload
~~~

---

## GitHub Actions

- 触发：push 到 main、推送 v* 标签、pull_request、workflow_dispatch
- Runner：macos-15
- 流程：checkout → 安装 XcodeGen → xcodegen generate → xcodebuild（Release / iphoneos / generic，全部签名关闭）→ 校验产物确实未签名 → 打 Payload → 上传 artifact → v* 标签自动发布 Release
- 产物名：AntigravityRemote-iOS15-TrollStore-Unsigned.ipa

---

## 安装到 TrollStore

1. 在 Actions 运行页面下载 artifact（AntigravityRemote-iOS15-Unsigned-IPA），或在 Releases 页面下载 .ipa。
2. 传到设备（AirDrop / 文件 App / 局域网）。
3. 在文件 App 中分享 .ipa，选择 TrollStore，点 Install。
4. 首次启动如提示本地网络权限，选择「允许」，否则局域网通道无法探测。

---

## 常见问题

**Q：为什么要关掉全部签名？**
TrollStore 使用自己的签名机制，开发者签名或自由证书会污染包体导致安装失败。本项目在 xcodebuild 与 project.yml 两侧都关闭签名。

**Q：局域网探测为什么把 4xx 也算可达？**
面板可能对未登录请求返回 401/403，但服务本身是活的。探测目标是可达性，因此 100~499 全部接受，只有超时、连接失败或 5xx 才算不可达。

**Q：蜂窝网络下为什么强制中转？**
蜂窝出口无法路由到家庭内网；跳过探测既省 2 秒等待，也让首屏更快。

**Q：桌面 UA 与自签证书开关为什么按主机保存？**
不同主机的部署方式不同（有的走 Nginx 自签 HTTPS，有的单独要求桌面布局），按主机保存更贴近真实使用。

**Q：Bonjour 扫不到服务？**
确认服务端广播了 _antigravity._tcp 或 _http._tcp，且设备与服务器在同一网段；iOS 15 首次扫描需要本地网络权限。

---

## 已知限制

- 未实现文件下载 / 上传选择器接管。
- 未实现多窗口（WKWebView 单实例）。
- 沉浸模式下安全区由系统控制。
- 未做 iPad 分屏专项适配（复用同一布局）。

---

## 许可

仅供学习与自用。请遵守 Google Antigravity 服务条款。
