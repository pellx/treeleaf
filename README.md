# 做题计时（iPad 自用）

需求见 [docs/PLAN.md](docs/PLAN.md)，任务进度见 [docs/TASKS.md](docs/TASKS.md)，核对记录见 [docs/REVIEW.md](docs/REVIEW.md)。

## 在 Mac 上编译

需要 Xcode 15 或更新版本，以及 XcodeGen。

```bash
brew install xcodegen
```

```bash
xcodegen generate
```

```bash
open IPadExercise.xcodeproj
```

在 Xcode 的 Signing & Capabilities 里选择自己的 Team，然后连上 iPad 运行。

命令行编译检查（不签名）：

```bash
xcodebuild -project IPadExercise.xcodeproj -scheme IPadExercise -destination 'generic/platform=iOS Simulator' build
```
