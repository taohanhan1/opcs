# 闲鱼助手 iOS 壳

WKWebView 套壳，加载网页版 `https://xy.yihaiyun.cn/messages`。

## 为什么不能直接给你 IPA

iOS 应用里的可执行文件是 arm64 Mach-O，只能用 Apple 的工具链编译（`xcodebuild`，运行在 macOS 上）。Windows 上没有这套工具链，所以这个仓库给你的是**完整源码 + 自动编译配置**，不是现成的 IPA。

## 三条路，选一条

### A. GitHub Actions（免费，不用 Mac）

1. 注册/登录 GitHub
2. 新建一个仓库，把本目录所有文件传上去（或 `git push`）
3. 打开仓库的 **Actions** 标签，等自动运行（也可以点 `Run workflow` 手动触发）
4. 约 5 分钟后，点进运行记录，页面底部 **Artifacts** 里下载 `XianYuAssistant-ipa`
5. 解压得到 `XianYuAssistant.ipa`

### B. 找一台 Mac

```bash
brew install xcodegen
xcodegen generate
open XianYuAssistant.xcodeproj
# Xcode 里选真机，配好 Team，Cmd+R 直接装到手机
```

### C. 在线 macOS 云主机

MacStadium、MacInCloud 之类，按小时计费。流程同 B。

## 拿到 IPA 之后

Actions 产出的是**未签名** IPA，iOS 不允许直接安装。用以下工具自签后装进手机：

- **Sideloadly**（Windows/macOS 客户端，填 Apple ID 直接签）
- **AltStore / SideloStore**（手机端常驻，7 天自动重签）
- **全能签 / 轻松签**（国内工具，导入 IPA + 证书签名）

免费 Apple ID 签出的应用 **7 天到期**，到期要重签一次。这是 Apple 的限制，不是这个 App 的问题。

## 改什么

| 需求 | 改哪里 |
|---|---|
| 换服务器地址 | `Sources/WebViewController.swift` 的 `kHomeURL` |
| 换应用名 | `project.yml` 的 `CFBundleDisplayName`、`Info.plist` |
| 换 Bundle ID | `project.yml` 的 `PRODUCT_BUNDLE_IDENTIFIER` |
| 换图标 | 在 Xcode 里加 `Assets.xcassets` 的 `AppIcon`，并删掉 `project.yml` 里的 `ASSETCATALOG_COMPILER_APPICON_NAME: ""` |
| 允许的站内域名 | `WebViewController.swift` 的 `internalHosts` |

## 已实现的行为

- 全屏加载，无地址栏
- 顶部细进度条
- 下拉刷新
- 侧滑返回（网页历史）
- 站内链接留在 App 内，站外链接跳系统浏览器
- `<input type="file">` 弹「拍照 / 从相册选择」，选完压缩到 1600px 再上传
- Cookie 与 localStorage 持久化，登录一次长期有效
- 断网时显示「连不上服务器」而不是白屏

## 已知限制

**切到后台或锁屏后收不到新消息提醒。** WKWebView 没有后台执行权限，JavaScript 一挂起，SSE 和轮询全停。这不是壳写得不对，是 iOS 的机制。

要真正收到推送，只有两条路：

1. **Bark**（App Store 免费）—— 服务端 POST 一个 URL，手机弹原生通知。我们后端加个通道就行。
2. **原生推送**（APNs）—— 需要开发者账号、证书、服务端集成，工作量大得多。

如果「及时知道有人发消息」是刚需，走 Bark；如果只是想要个桌面图标，这个壳足够了。
