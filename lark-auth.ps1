# 给"这个文件夹里的机器人"重新授权飞书用户身份（只授权它自己的飞书应用，不会授权到别的机器人）
#   双击同目录的 lark-auth.cmd，或在普通 PowerShell 里运行 .\lark-auth.ps1
#   不要在 Claude / Codex 等打包应用的终端里运行：那里保存的授权，后台的机器人读不到。
#   .\lark-auth.ps1 -StatusOnly   只查看这个机器人的授权状态，不发起授权
param([string]$Domain = 'all', [switch]$StatusOnly)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot

# 读 config.json：机器人名字和它用的飞书 profile
$cfgPath = Join-Path $root 'config.json'
if (-not (Test-Path $cfgPath)) { throw "找不到 $cfgPath" }
$cfg = Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
$botName = if ($cfg.botName) { [string]$cfg.botName } else { '小八' }
$profile = [string]$cfg.larkProfile
if (-not $profile) { throw "config.json 里没有 larkProfile：请先写明这个机器人用的飞书 profile（lark-cli profile list 可以看到），避免授权到别的机器人。" }
if ($profile -notmatch '^[A-Za-z0-9_-]{1,64}$') { throw "config.json 里的 larkProfile 不合法：$profile" }
if ($Domain -notmatch '^[a-z,_-]{1,200}$') { throw "Domain 参数不合法：$Domain" }

# 找 lark-cli（和桥接一样优先用 npm 全局装的原生 exe）
$lark = Join-Path $env:APPDATA 'npm\node_modules\@larksuite\cli\bin\lark-cli.exe'
if (-not (Test-Path $lark)) {
    $cmd = Get-Command lark-cli -ErrorAction SilentlyContinue
    if (-not $cmd) { throw '找不到 lark-cli，请先安装：npm i -g @larksuite/cli' }
    $lark = $cmd.Source
}

function Get-AuthSummary {
    $raw = & $lark --profile $profile auth status 2>$null | Out-String
    try { $j = $raw | ConvertFrom-Json } catch { return $null }
    $u = $j.identities.user
    [pscustomobject]@{ AppId = $j.appId; Status = $u.tokenStatus; User = $u.userName; RefreshUntil = $u.refreshExpiresAt }
}

$before = Get-AuthSummary
if ($StatusOnly) {
    Write-Host "【$botName】profile=$profile  飞书应用=$($before.AppId)  用户=$($before.User)  状态=$($before.Status)  自动续期到=$($before.RefreshUntil)"
    return
}
Write-Host ''
Write-Host "  正在给【$botName】授权" -ForegroundColor Cyan
Write-Host "  飞书应用 ID：$($before.AppId)    profile：$profile"
Write-Host "  当前状态：$($before.Status)"
Write-Host ''
Write-Host '  浏览器打开授权页后，请确认页面上的应用就是这个机器人，再点同意。' -ForegroundColor Yellow
Write-Host '  授权完成前不要关闭这个窗口。'
Write-Host ''

& $lark --profile $profile auth login --domain $Domain
$code = $LASTEXITCODE

$after = Get-AuthSummary
Write-Host ''
if ($code -eq 0 -and $after.Status -eq 'valid') {
    Write-Host "  ✅ 【$botName】授权成功（用户 $($after.User)，飞书应用 $($after.AppId)）" -ForegroundColor Green
    if ($after.RefreshUntil) { Write-Host "  自动续期有效到：$($after.RefreshUntil)，之后需要再运行一次本脚本。" }
} else {
    Write-Host "  ❌ 【$botName】授权没有完成（状态：$($after.Status)，退出码 $code），请重新运行本脚本。" -ForegroundColor Red
}
Write-Host ''
