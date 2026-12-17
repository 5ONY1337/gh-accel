param(
    [switch]$Restore,
    [switch]$Optimize,
    [switch]$Pause
)
# ============================================================================
#  GitHub 访问加速 · 单文件版（hosts 条目 + 候选 IP + 测速 + 写入/还原）
#
#  直接运行（写入内置已测通的 hosts 条目并校验）:
#      powershell -NoProfile -ExecutionPolicy Bypass -File .\github-accel.ps1
#  重新测速选最优 IP 再写入（约 1 分钟）:
#      powershell -NoProfile -ExecutionPolicy Bypass -File .\github-accel.ps1 -Optimize
#  移除本脚本写入的 hosts 块，恢复原状:
#      powershell -NoProfile -ExecutionPolicy Bypass -File .\github-accel.ps1 -Restore
#
#  说明：非管理员运行时会自动弹出 UAC 提权；原 hosts 首次运行自动备份为
#        hosts.bak-github-accel。raw/objects/avatars 等共用 185.199.x 段，
#        DNS 解析本就正确，故不写 hosts，交由 DNS 轮询。
# ============================================================================
$ErrorActionPreference = "Stop"
trap {
    Write-Host ("[错误] " + $_.Exception.Message) -ForegroundColor Red
    if ($Pause -and -not [Console]::IsInputRedirected) { try { Read-Host "按 Enter 关闭窗口" | Out-Null } catch {} }
    exit 1
}
$hostsPath = Join-Path $env:SystemRoot "System32\drivers\etc\hosts"
$beginTag  = "# GitHub-Accel-BEGIN"
$endTag    = "# GitHub-Accel-END"
$backupPath = $hostsPath + ".bak-github-accel"

# ---- 内置 hosts 条目（2026-12-17 实测通过并校验证书）-----------------------
$StaticEntries = @(
    "140.82.116.3 github.com",
    "140.82.116.3 www.github.com",
    "140.82.113.6 api.github.com",
    "20.6.7.16 codeload.github.com"
)

# ---- 候选 IP 表（-Optimize 时逐个测速）------------------------------------
$Targets = @(
    @{ Host = "github.com";           Url = "https://github.com/";                                                    IPs = @("140.82.116.3", "57.155.223.240", "20.207.73.82", "20.205.243.166", "20.247.166.64", "20.200.245.247", "4.237.22.38", "20.27.177.113", "20.233.83.145") },
    @{ Host = "api.github.com";       Url = "https://api.github.com/";                                                IPs = @("140.82.113.6", "20.205.243.168", "140.82.112.6", "20.200.245.248") },
    @{ Host = "codeload.github.com";  Url = "https://codeload.github.com/octocat/Hello-World/zip/refs/heads/master";  IPs = @("140.82.112.9", "20.205.243.165", "20.6.7.16", "20.247.166.65") }
)

# ---- 自动提权 ---------------------------------------------------------------
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $argLine = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Pause"
    if ($Restore)  { $argLine += " -Restore" }
    if ($Optimize) { $argLine += " -Optimize" }
    try {
        Start-Process -FilePath "powershell.exe" -Verb RunAs -ArgumentList $argLine | Out-Null
    } catch {
        Write-Host "[错误] 提权被取消或失败，请以管理员身份打开 PowerShell 后重试。" -ForegroundColor Red
        exit 1
    }
    exit
}

# ---- 工具函数 ---------------------------------------------------------------
function Test-Candidate {
    param([string]$HostName, [string]$Url, [string]$IP)
    $out = & curl.exe -s -o NUL -w "%{http_code}|%{time_total}" --resolve "${HostName}:443:${IP}" $Url --max-time 5 2>$null
    $p = "$out".Split("|")
    if ($p.Count -lt 2) { return $null }
    if ($p[0] -notin @("200", "301", "302")) { return $null }
    $t = 0.0
    if (-not [double]::TryParse($p[1], [ref]$t)) { return $null }
    return [pscustomobject]@{ IP = $IP; Time = $t }
}

function Get-ProbedEntries {
    $entries = @()
    foreach ($t in $Targets) {
        $best = $null
        foreach ($ip in $t.IPs) {
            $r = Test-Candidate -HostName $t.Host -Url $t.Url -IP $ip
            if ($r -and ($null -eq $best -or $r.Time -lt $best.Time)) { $best = $r }
        }
        if ($best) {
            Write-Host ("  {0,-22} -> {1,-16} {2:N2}s" -f $t.Host, $best.IP, $best.Time) -ForegroundColor Gray
            $entries += ("{0} {1}" -f $best.IP, $t.Host)
            if ($t.Host -eq "github.com") { $entries += ("{0} www.github.com" -f $best.IP) }
        } else {
            Write-Host ("  {0,-22} -> 无可用 IP，沿用内置条目" -f $t.Host) -ForegroundColor Yellow
            $static = @($StaticEntries | Where-Object { $_ -match (" " + [regex]::Escape($t.Host) + "$") })
            if ($t.Host -eq "github.com") {
                $static = @("140.82.116.3 github.com", "140.82.116.3 www.github.com")
            }
            $entries += $static
        }
    }
    return $entries
}

function Set-HostsBlock {
    param([string[]]$Entries, [string]$Stamp)
    if ((Test-Path $hostsPath) -and -not (Test-Path $backupPath)) {
        Copy-Item $hostsPath $backupPath -Force
        Write-Host "  已备份原 hosts -> $backupPath" -ForegroundColor Gray
    }
    $lines = @()
    if (Test-Path $hostsPath) {
        $raw = @(Get-Content $hostsPath -Encoding UTF8 -ErrorAction SilentlyContinue)
        $skip = $false
        foreach ($line in $raw) {
            if ($line -match [regex]::Escape($beginTag)) { $skip = $true; continue }
            if ($line -match [regex]::Escape($endTag))   { $skip = $false; continue }
            if (-not $skip) { $lines += $line }
        }
    }
    $block = @()
    $block += "$beginTag (auto-generated $Stamp)"
    $block += $Entries
    $block += $endTag
    $text = (($lines -join "`r`n").TrimEnd() + "`r`n`r`n" + ($block -join "`r`n") + "`r`n")
    $item = Get-Item $hostsPath
    if ($item.IsReadOnly) { $item.IsReadOnly = $false }
    [System.IO.File]::WriteAllText($hostsPath, $text, (New-Object System.Text.UTF8Encoding($false)))
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    & ipconfig /flushdns | Out-Null
}

function Remove-HostsBlock {
    if (-not (Test-Path $hostsPath)) { return }
    $lines = @()
    $skip = $false
    foreach ($line in @(Get-Content $hostsPath -Encoding UTF8)) {
        if ($line -match [regex]::Escape($beginTag)) { $skip = $true; continue }
        if ($line -match [regex]::Escape($endTag))   { $skip = $false; continue }
        if (-not $skip) { $lines += $line }
    }
    $item = Get-Item $hostsPath
    if ($item.IsReadOnly) { $item.IsReadOnly = $false }
    [System.IO.File]::WriteAllText($hostsPath, (($lines -join "`r`n").TrimEnd() + "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    & ipconfig /flushdns | Out-Null
}

function Test-Live {
    $ok = $true
    $map = @(
        @{ Name = "github.com";          Url = "https://github.com/" },
        @{ Name = "api.github.com";      Url = "https://api.github.com/" },
        @{ Name = "codeload.github.com"; Url = "https://codeload.github.com/octocat/Hello-World/zip/refs/heads/master" }
    )
    foreach ($m in $map) {
        $out = & curl.exe -s -o NUL -w "%{http_code}|%{time_total}" $m.Url --max-time 8 -L 2>$null
        $p = "$out".Split("|")
        $pass = ($p[0] -in @("200", "301", "302"))
        if (-not $pass) { $ok = $false }
        $color = if ($pass) { "Green" } else { "Red" }
        Write-Host ("  {0,-22} HTTP {1}  {2}s" -f $m.Name, $p[0], $p[1]) -ForegroundColor $color
    }
    return $ok
}

# ---- 主流程 -----------------------------------------------------------------
Write-Host ""
Write-Host "GitHub 访问加速" -ForegroundColor Cyan
Write-Host "---------------------------------------------" -ForegroundColor DarkGray

if ($Restore) {
    Remove-HostsBlock
    Write-Host "已移除 GitHub-Accel hosts 块并刷新 DNS。原备份保留在: $backupPath" -ForegroundColor Green
} else {
    $stamp = Get-Date -Format "yyyy-MM-dd HH:mm"
    $entries = @($StaticEntries)

    if ($Optimize) {
        Write-Host "[1/3] 正在测速候选 IP ..." -ForegroundColor Gray
        $entries = @(Get-ProbedEntries)
    } else {
        Write-Host "[1/3] 使用内置已测通条目 (加 -Optimize 可重新测速)" -ForegroundColor Gray
    }

    Write-Host "[2/3] 写入 hosts 并刷新 DNS ..." -ForegroundColor Gray
    Set-HostsBlock -Entries $entries -Stamp $stamp

    Write-Host "[3/3] 校验实际请求：" -ForegroundColor Gray
    $ok = Test-Live
    if (-not $ok -and -not $Optimize) {
        Write-Host "  内置条目有失败，自动改为逐 IP 测速后重写 ..." -ForegroundColor Yellow
        $entries = @(Get-ProbedEntries)
        Set-HostsBlock -Entries $entries -Stamp $stamp
        Write-Host "  重写完成，再次校验：" -ForegroundColor Gray
        $ok = Test-Live
    }
    if ($ok) {
        Write-Host "完成，全部可用。当前 hosts 条目：" -ForegroundColor Green
    } else {
        Write-Host "完成，但仍有域名不通（多为网络层临时限流/阻断，脚本无法解决）。当前 hosts 条目：" -ForegroundColor Yellow
    }
    $blockLines = @()
    $inBlock = $false
    foreach ($l in @(Get-Content $hostsPath -Encoding UTF8)) {
        if ($l -match [regex]::Escape($beginTag)) { $inBlock = $true }
        if ($inBlock) { $blockLines += $l }
        if ($l -match [regex]::Escape($endTag)) { $inBlock = $false }
    }
    $blockLines | ForEach-Object { Write-Host "  $_" -ForegroundColor Gray }
}

if ($Pause) {
    Write-Host ""
    if (-not [Console]::IsInputRedirected) {
        try { Read-Host "按 Enter 关闭窗口" | Out-Null } catch {}
    }
}
