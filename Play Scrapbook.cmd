@echo off
setlocal
cd /d "%~dp0" || exit /b 1
set "SCRAPBOOK_LAUNCHER=%~f0"
powershell.exe -NoProfile -Command "$src=[IO.File]::ReadAllText($env:SCRAPBOOK_LAUNCHER); & ([scriptblock]::Create(($src -split '# POWERSHELL-BEGIN',3)[2]))"
if errorlevel 1 pause
exit /b
# POWERSHELL-BEGIN
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
$repo='TheCheaterFromEstonia/cagebound-3d'
$exe=Join-Path $PWD 'Scrapbook.exe'
$temp=Join-Path $PWD ([guid]::NewGuid().ToString()+'.download')
function Get-GameHash($file) {
    $stream=[IO.File]::OpenRead($file)
    $sha=[Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','') }
    finally { $stream.Dispose(); $sha.Dispose() }
}
function Test-GameOpen {
    return [bool](Get-Process -Name Scrapbook -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe })
}
if (Test-GameOpen) { Write-Host 'Scrapbook is already open. Close it before updating.'; exit 1 }
try {
    Write-Host 'Checking for Scrapbook nightlies...'
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    $releases=Invoke-RestMethod "https://api.github.com/repos/$repo/releases?per_page=50" -TimeoutSec 10 -Headers @{'User-Agent'='Scrapbook-Updater'}
    $release=$releases | Where-Object { $_.prerelease -and !$_.draft -and $_.tag_name -match '^v[0-9.]+-nightly[.][a-zA-Z0-9.-]+$' -and $_.assets.name -contains 'Scrapbook.exe' } | Sort-Object published_at -Descending | Select-Object -First 1
    $asset=$release.assets | Where-Object name -eq 'Scrapbook.exe'
    $url="https://github.com/$repo/releases/download/$($release.tag_name)/Scrapbook.exe"
    if (!$asset -or $asset.browser_download_url -cne $url -or $asset.digest -notmatch '^sha256:[a-f0-9]{64}$') { throw 'No verified nightly available.' }
    $expected=$asset.digest.Substring(7)
    if (!(Test-Path -LiteralPath $exe) -or (Get-GameHash $exe) -ne $expected) {
        Write-Host "Downloading $($release.tag_name)..."
        & "$env:SystemRoot\System32\curl.exe" -q --fail --location --proto '=https' --connect-timeout 12 --max-time 600 --progress-bar --output $temp $url
        if ($LASTEXITCODE -ne 0 -or (Get-Item -LiteralPath $temp).Length -ne $asset.size -or (Get-GameHash $temp) -ne $expected) { throw 'Download failed verification.' }
        if (Test-GameOpen) { throw 'Game is running.' }
        if (Test-Path -LiteralPath $exe) { [IO.File]::Replace($temp,$exe,($temp+'.old')); Remove-Item -LiteralPath ($temp+'.old') }
        else { [IO.File]::Move($temp,$exe) }
    }
    Write-Host "Ready: $($release.tag_name)"
} catch {
    Write-Warning $_.Exception.Message
    if (!(Test-Path -LiteralPath $exe)) { exit 1 }
    Write-Host 'Update skipped. Using your existing game.'
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp }
}
if ($env:SCRAPBOOK_CHECK_ONLY -ne '1' -and !(Test-GameOpen)) { Start-Process -FilePath $exe }
