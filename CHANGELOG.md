# Changelog

遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/) 与 [Semantic Versioning](https://semver.org/lang/zh-CN/)。

## [1.0.0] - 2026-12-17

### Added
- `一键加速GitHub.bat`：双击入口，检测管理员权限，非管理员自动 UAC 提权，参数原样转发。
- `github-accel.ps1`：自包含主脚本
  - 内置已测通 hosts 条目（github.com / www.github.com / api.github.com / codeload.github.com）
  - 三个候选 IP 表与 `curl --resolve` 测速
  - 写入后三个域名在线校验，失败自动改为逐 IP 测速重写
  - 首次运行备份原 hosts 到 `hosts.bak-github-accel`
  - `-Restore` 移除 `# GitHub-Accel-BEGIN..END` 块
  - 写入后 `Clear-DnsClientCache` + `ipconfig /flushdns`
  - `-Optimize` 重新测速选最快 IP
- 实测：三域名全部 HTTP 200，bat 退出码 0。
