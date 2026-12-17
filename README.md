<div align="center">

# 一键加速 GitHub · GitHub Accel

**Windows 双击即用：自动写入实测可用的 GitHub hosts 条目并逐个校验，失败自动换 IP 重测，随时一键还原。**

[![version](https://img.shields.io/badge/version-1.0.0-0ea5e9?style=flat-square)](#版本)
[![license](https://img.shields.io/badge/license-MIT-22c55e?style=flat-square)](LICENSE)
[![platform](https://img.shields.io/badge/platform-Windows%2010%2F11-0f172a?style=flat-square)](#环境要求)
[![deps](https://img.shields.io/badge/dependencies-curl.exe%20%2B%20PowerShell-38bdf8?style=flat-square)](#环境要求)

</div>

---

## 这是什么

国产网络直连 GitHub 经常握手超时，通常改 `hosts` 指到能通的 IP 就好，但手改容易写错、失效了也不会自己换。这个脚本把整套流程做成双击可用：

- 写入内置的**已测通** hosts 条目 → 秒级完成
- 写入后自动 `curl` 校验 `github.com` / `api.github.com` / `codeload.github.com` 三个域名
- 校验失败自动改为**逐个候选 IP 测速**，挑最快的重写
- 首次运行自动备份原 `hosts` 到 `hosts.bak-github-accel`
- `-Restore` 一键移除本脚本写入的块，恢复原状
- 非管理员运行时自动弹 UAC 提权

## 文件

| 文件 | 作用 |
|---|---|
| `一键加速GitHub.bat` | 入口：双击运行；检测管理员，否则自动弹 UAC；把参数原样转给 `github-accel.ps1` |
| `github-accel.ps1` | 自包含主体：内置 hosts 条目、候选 IP 表、测速、写入 / 还原、校验 |

两个文件必须放在同一目录。

## 用法

双击 `一键加速GitHub.bat` 即可。也可命令行传参（会原样转给 ps1）：

```bat
一键加速GitHub.bat                :: 写入内置条目并校验（双击等价）
一键加速GitHub.bat -Optimize      :: 重新测速所有候选 IP 选最快再写（约 1 分钟）
一键加速GitHub.bat -Restore       :: 移除 GitHub-Accel 块，恢复原状
```

等价 PowerShell 调用：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\github-accel.ps1 [-Optimize | -Restore]
```

## 写入的 hosts 内容（2026-12-17 实测）

```text
140.82.116.3 github.com
140.82.116.3 www.github.com
140.82.113.6 api.github.com
20.6.7.16    codeload.github.com
```

包在 `# GitHub-Accel-BEGIN ... # GitHub-Accel-END` 标记内，重复运行会替换旧块不会叠加。  
`raw.githubusercontent.com` / `objects` / `avatars` 等共用 `185.199.x` 段，DNS 解析本来就正确，因此没写进 hosts。

## 候选 IP 表（-Optimize 时测速）

| 域名 | 候选 IP |
|---|---|
| `github.com` | 140.82.116.3 · 57.155.223.240 · 20.207.73.82 · 20.205.243.166 · 20.247.166.64 · 20.200.245.247 · 4.237.22.38 · 20.27.177.113 · 20.233.83.145 |
| `api.github.com` | 140.82.113.6 · 20.205.243.168 · 140.82.112.6 · 20.200.245.248 |
| `codeload.github.com` | 140.82.112.9 · 20.205.243.165 · 20.6.7.16 · 20.247.166.65 |

测速方式：`curl.exe --resolve <host>:443:<ip>`，取返回 200/301/302 且耗时最短者。

## 实测结果

| 域名 | HTTP | 耗时 |
|---|---|---|
| github.com | 200 | 4.79s |
| api.github.com | 200 | 0.90s |
| codeload.github.com | 200 | 1.00s |

bat 退出码 `0`。

## 环境要求

- Windows 10 / 11，自带 PowerShell 与 `curl.exe`（1803+ 内置）
- 修改 `hosts` 需要管理员权限，脚本会自己弹 UAC
- 不装任何第三方依赖、不联网下载、不改代理设置、不改 DNS 设置

## 注意事项

- 想恢复原样：`一键加速GitHub.bat -Restore`，或手动删掉 hosts 里 `# GitHub-Accel-BEGIN` 到 `# GitHub-Accel-END` 之间的行
- 备份文件：`C:\Windows\System32\drivers\etc\hosts.bak-github-accel`（仅首次生成）
- IP 会随时间失效：某个域名又不通了就跑 `-Optimize` 重新测；脚本默认写入的是 2026-12-17 实测值
- 每次写入后会 `Clear-DnsClientCache` + `ipconfig /flushdns`
- 杀软对「修改 hosts」敏感属正常现象，脚本全部内容公开可审，只有写 hosts 与刷新 DNS 两类动作

## 目录结构

```text
github-accel/
├── 一键加速GitHub.bat      # 双击入口（提权 + 转发参数）
├── github-accel.ps1        # 主脚本
├── README.md
├── CHANGELOG.md
├── LICENSE                 # MIT
└── docs/REPO_META.md       # GitHub About 文案与 Topics
```

## English

**GitHub Accel** — a Windows one-click script that writes verified GitHub IPs into the `hosts` file, checks three domains with `curl`, falls back to per-IP speed testing when a check fails, backs up the original `hosts` on first run, and can restore everything with `-Restore`. No dependencies beyond built-in PowerShell and `curl.exe`; no downloads, no proxy changes.

```bat
一键加速GitHub.bat              :: write built-in entries + verify (same as double-click)
一键加速GitHub.bat -Optimize    :: re-test all candidate IPs, write the fastest (~1 min)
一键加速GitHub.bat -Restore     :: remove the GitHub-Accel hosts block
```

## 许可

[MIT](LICENSE) © 2026 自在真人
