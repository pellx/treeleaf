# 做题计时（iPad 自用）

需求见 [docs/PLAN.md](docs/PLAN.md)，任务进度见 [docs/TASKS.md](docs/TASKS.md)，核对记录见 [docs/REVIEW.md](docs/REVIEW.md)。

## 编译与安装

没有 Mac：用 GitHub Actions 在云端编译，上传到 TestFlight，再装到 iPad。一次性配置步骤见 [docs/SETUP-CI.md](docs/SETUP-CI.md)。

- 推送到 `main`：编译、签名并上传 TestFlight（[.github/workflows/ios.yml](.github/workflows/ios.yml)）。
- 提交 PR：只在模拟器上做编译检查。
- 工程由 [project.yml](project.yml)（XcodeGen）生成，仓库里不存 `.xcodeproj`。
