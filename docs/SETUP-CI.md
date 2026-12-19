# 用 GitHub Actions 编译并发布到 TestFlight（不需要 Mac）

整个流程：代码推送到 GitHub 的 `main` 分支 → GitHub 的 Mac 机器编译、签名 → 上传到 App Store Connect → iPad 上的 TestFlight App 安装。

下面这些都在 Windows 的浏览器里完成，只需要做一次。**密钥只填进 GitHub 的 Secrets，不要发给任何人（包括 Claude）。**

## 1. 建 GitHub 仓库

1. 在 github.com 新建仓库，例如 `ipad-exercise`。
   - **私有仓库**：macOS 机器按 10 倍计费分钟。免费账户每月 2000 分钟，换算后约 200 分钟 macOS 时间，大约够 20–30 次构建。
   - **公开仓库**：Actions 免费不限时，但代码公开（密钥在 Secrets 里，不会公开）。
2. 在 Claude 里连接 GitHub（对话里出现 Connect GitHub 按钮就点它），然后把仓库名告诉 Claude。

## 2. 注册 Bundle ID

1. 打开 https://developer.apple.com/account/resources/identifiers/list ，点 ＋ → App IDs → App。
2. Description 填 `做题计时`，Bundle ID 选 Explicit，填一个你自己的，例如 `com.你的名字.ipadexercise`（全球唯一，之后不能改）。
3. Capabilities 不用勾，保存。

## 3. 在 App Store Connect 建 App

1. 打开 https://appstoreconnect.apple.com/apps ，点 ＋ → 新建 App。
2. 平台选 iOS，名称填 `做题计时`（若重名就加个后缀），语言简体中文，套装 ID 选第 2 步注册的 Bundle ID，SKU 随便填（如 `ipadexercise`）。
3. 不需要提交审核。TestFlight「内部测试」不需要审核。

## 4. 建 App Store Connect API 密钥

1. 打开 https://appstoreconnect.apple.com/access/integrations/api ，选「团队密钥」，生成一个新密钥。
2. 名称随便填，**访问权限选「管理」(Admin)**。CI 需要它来自动创建发布证书和描述文件。
3. 记下 **Issuer ID**（页面顶部）和 **密钥 ID**，下载 `.p8` 文件（**只能下载一次**，妥善保存）。

## 5. 查 Team ID

https://developer.apple.com/account → 会员资格详细信息 → 团队 ID（10 位字母数字）。

## 6. 在 GitHub 仓库里填配置

仓库页面 → Settings → Secrets and variables → Actions。

**Secrets**（New repository secret）：

| 名称 | 填什么 |
|---|---|
| `APPLE_TEAM_ID` | 第 5 步的团队 ID |
| `ASC_KEY_ID` | 第 4 步的密钥 ID |
| `ASC_ISSUER_ID` | 第 4 步的 Issuer ID |
| `ASC_KEY_P8` | 用记事本打开 `.p8` 文件，**整段复制**（包括 `-----BEGIN PRIVATE KEY-----` 和 `-----END PRIVATE KEY-----` 两行） |
| `NTFY_TOPIC` | 可选。ntfy 主题名（随机长名字），构建成功/失败会推送到 iPad |

**Variables**（切到 Variables 标签页 → New repository variable）：

| 名称 | 填什么 |
|---|---|
| `BUNDLE_ID` | 第 2 步注册的 Bundle ID |

## 7. 运行

- 推送到 `main` 会自动运行；也可以在仓库 Actions 页面选「iOS 编译与 TestFlight」→ Run workflow 手动运行。
- 成功后等 5–30 分钟，App Store Connect 处理完，build 会出现在 TestFlight 里。
- 第一次：App Store Connect → 你的 App → TestFlight → 内部测试 → ＋ 新建群组，把自己加进去并勾选「自动分发」。之后每个新 build 都会自动推给你。
- iPad 上从 App Store 安装 **TestFlight**，用同一个 Apple ID 登录，就能安装和更新「做题计时」。

## 出错时

- 在 Actions 页面打开失败的那次运行，把红色步骤的报错原文复制给 Claude。
- 常见问题：
  - 「缺少配置」：第 6 步有漏填。
  - 签名或证书相关错误：确认 API 密钥权限是「管理」(Admin)，以及 `APPLE_TEAM_ID` 正确。
  - 上传时报找不到 App：第 3 步的 App 没建，或 `BUNDLE_ID` 和第 2 步不一致。
  - 运行一开始就报找不到 `macos-26` 机器：告诉 Claude，改成当前可用的 macOS 镜像。
