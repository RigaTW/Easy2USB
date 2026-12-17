# Easy2USB 線上更新（從 GitHub Releases 下載最新版）

# ===== 發佈設定：GitHub 帳號與專案名稱 =====
$Script:AppRepoOwner = 'YOUR_GITHUB_NAME'
$Script:AppRepoName  = 'Easy2USB'
# ===========================================

$Script:AppRoot    = Split-Path $PSScriptRoot
$Script:AppVersion = '0.0.0'
try { $Script:AppVersion = ((Get-Content (Join-Path $AppRoot 'VERSION') -ErrorAction Stop) | Select-Object -First 1).Trim() } catch {}
$Script:AppRepoUrl = "https://github.com/$AppRepoOwner/$AppRepoName"

function Test-UpdateConfigured { return ($AppRepoOwner -and $AppRepoOwner -ne 'YOUR_GITHUB_NAME') }

# 查詢最新版本；不依賴其他函式，可以放到背景執行
$Script:ReleaseQuery = {
    param([string]$Owner, [string]$Repo)
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $r = Invoke-RestMethod -Uri "https://api.github.com/repos/$Owner/$Repo/releases/latest" `
            -Headers @{ 'User-Agent' = 'Easy2USB' } -TimeoutSec 10
        $zip = $r.assets | Where-Object { $_.name -like '*.zip' } | Select-Object -First 1
        $sha = $r.assets | Where-Object { $_.name -like '*.sha256' } | Select-Object -First 1
        [pscustomobject]@{
            Ok = [bool]$zip; Version = ($r.tag_name -replace '^[vV]', ''); Page = $r.html_url; Notes = [string]$r.body
            ZipUrl = $zip.browser_download_url; ShaUrl = $sha.browser_download_url
            Error = $(if ($zip) { '' } else { '這個版本沒有 .zip 安裝包' })
        }
    } catch {
        [pscustomobject]@{ Ok = $false; Error = $_.Exception.Message }
    }
}

function Test-NewerVersion([string]$Remote, [string]$Local) {
    try { return ([version]$Remote -gt [version]$Local) } catch { return $false }
}

# 下載、驗證、解壓縮，然後交給 Apply-Update.ps1 在本程式關閉後覆蓋檔案並重新開啟
function Start-AppUpdate($Info, [string]$RelaunchBat) {
    $work = Join-Path $env:TEMP ('Easy2USB-update-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Force -Path $work | Out-Null
    $zip = Join-Path $work 'package.zip'
    $headers = @{ 'User-Agent' = 'Easy2USB' }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $ProgressPreference = 'SilentlyContinue'
    Invoke-WebRequest -Uri $Info.ZipUrl -OutFile $zip -UseBasicParsing -Headers $headers -TimeoutSec 120

    if ($Info.ShaUrl) {
        $shaText = (Invoke-WebRequest -Uri $Info.ShaUrl -UseBasicParsing -Headers $headers -TimeoutSec 30).Content
        if ($shaText -is [byte[]]) { $shaText = [Text.Encoding]::ASCII.GetString($shaText) }
        $expected = ([regex]::Match($shaText, '[0-9a-fA-F]{64}')).Value
        $actual = (Get-FileHash -Path $zip -Algorithm SHA256).Hash
        if (-not $expected -or $expected -ne $actual) { throw '下載的檔案驗證失敗（SHA256 不符），已取消更新。' }
    }

    $extract = Join-Path $work 'extracted'
    Expand-Archive -Path $zip -DestinationPath $extract -Force
    $src = $extract
    if (-not (Test-Path (Join-Path $src 'VERSION'))) {
        $sub = Get-ChildItem $extract -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'VERSION') } | Select-Object -First 1
        if (-not $sub) { throw '安裝包格式不正確（找不到 VERSION）。' }
        $src = $sub.FullName
    }

    $applier = Join-Path $work 'Apply-Update.ps1'
    Copy-Item (Join-Path $PSScriptRoot 'Apply-Update.ps1') $applier -Force
    $argStr = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$applier`" -Source `"$src`" -Target `"$AppRoot`" -ParentPid $PID -Relaunch `"$RelaunchBat`""
    Start-Process powershell.exe -ArgumentList $argStr
}
