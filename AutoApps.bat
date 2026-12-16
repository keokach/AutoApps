@echo off
chcp 65001 >nul
fltmc >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting administrator rights...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s = Get-Content -Raw -Encoding UTF8 '%~f0'; $i = $s.LastIndexOf('#PSBEGIN'); Invoke-Expression $s.Substring($i + 8)"
exit /b
#PSBEGIN
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Host.UI.RawUI.WindowTitle = 'AutoApps - Windows app installer'

try {
    $ui = $Host.UI.RawUI
    $max = $ui.MaxWindowSize
    $h = [Math]::Min(46, $max.Height)
    $w = [Math]::Min(100, $max.Width)
    $buf = $ui.BufferSize
    if ($buf.Height -lt $h) { $buf.Height = $h; $ui.BufferSize = $buf }
    if ($buf.Width -lt $w) { $buf.Width = $w; $ui.BufferSize = $buf }
    $win = $ui.WindowSize
    $win.Height = $h
    $win.Width = $w
    $ui.WindowSize = $win
} catch { }

$apps = @(
    @{ Name = 'Python (latest)';   Id = '';                              Cat = 'Programming' },
    @{ Name = 'VS Code';           Id = 'Microsoft.VisualStudioCode';    Cat = 'Programming' },
    @{ Name = 'Docker Desktop';    Id = 'Docker.DockerDesktop';          Cat = 'Programming' },
    @{ Name = 'Git';               Id = 'Git.Git';                       Cat = 'Programming' },
    @{ Name = 'Discord';           Id = 'Discord.Discord';               Cat = 'Communication' },
    @{ Name = 'Telegram';          Id = 'Telegram.TelegramDesktop';      Cat = 'Communication' },
    @{ Name = 'Obsidian';          Id = 'Obsidian.Obsidian';             Cat = 'Communication' },
    @{ Name = 'Steam';             Id = 'Valve.Steam';                   Cat = 'Games' },
    @{ Name = 'Epic Games Store';  Id = 'EpicGames.EpicGamesLauncher';   Cat = 'Games' },
    @{ Name = 'EA app';            Id = 'ElectronicArts.EADesktop';      Cat = 'Games' },
    @{ Name = 'Ubisoft Connect';   Id = 'Ubisoft.Connect';               Cat = 'Games' },
    @{ Name = 'Google Chrome';     Id = 'Google.Chrome';                 Cat = 'Browsers' },
    @{ Name = 'Google Chrome Dev'; Id = 'Google.Chrome.Dev.EXE';         Cat = 'Browsers' },
    @{ Name = 'Mozilla Firefox';   Id = 'Mozilla.Firefox';               Cat = 'Browsers' },
    @{ Name = 'Yandex Browser';    Id = 'Yandex.Browser';                Cat = 'Browsers' },
    @{ Name = 'Amnezia VPN';       Id = 'AmneziaVPN.AmneziaVPN';         Cat = 'Other' },
    @{ Name = 'WireGuard';         Id = 'WireGuard.WireGuard';           Cat = 'Other' },
    @{ Name = 'OpenVPN';           Id = 'OpenVPNTechnologies.OpenVPN';   Cat = 'Other' },
    @{ Name = 'VLC';               Id = 'VideoLAN.VLC';                  Cat = 'Other' },
    @{ Name = 'qBittorrent';       Id = 'qBittorrent.qBittorrent';       Cat = 'Other' },
    @{ Name = 'WinRAR';            Id = 'RARLab.WinRAR';                 Cat = 'Other' },
    @{ Name = '7-Zip';             Id = '7zip.7zip';                     Cat = 'Other' }
)

# winget exit code: no applicable upgrade found (app already at latest version)
$NO_UPGRADE = -1978335189

function Update-InstalledStatus {
    Write-Host ('  Checking installed apps ({0}), please wait...' -f $apps.Count) -ForegroundColor DarkGray
    foreach ($app in $apps) {
        winget list --id $app.Id -e --output-locale en-US --accept-source-agreements 2>&1 | Out-Null
        $app.Installed = ($LASTEXITCODE -eq 0)
    }
}

function Parse-Numbers {
    param([string]$Choice, [int]$Max)
    $result = @()
    $tokens = $Choice -split '[\s,]+' | Where-Object { $_ -ne '' }
    foreach ($t in $tokens) {
        if ($t -match '^\d+$' -and [int]$t -ge 1 -and [int]$t -le $Max) {
            $result += ([int]$t - 1)
        } else {
            Write-Host ('  Unknown option: "{0}"' -f $t) -ForegroundColor Yellow
            return $null
        }
    }
    if ($result.Count -eq 0) { return $null }
    return , @($result | Select-Object -Unique)
}

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Host '  winget was not found.' -ForegroundColor Red
    Write-Host '  Open Microsoft Store, install/update "App Installer", then run this script again.'
    Read-Host '  Press Enter to exit'
    exit 1
}

$pyApp = $apps | Where-Object { $_.Name -like 'Python*' }
$searchOut = winget search 'Python.Python.3' --source winget --output-locale en-US --accept-source-agreements 2>&1 | Out-String
$minors = [regex]::Matches($searchOut, 'Python\.Python\.3\.(\d+)') | ForEach-Object { [int]$_.Groups[1].Value }
if ($minors.Count -gt 0) {
    $maxMinor = ($minors | Measure-Object -Maximum).Maximum
    $pyApp.Id = 'Python.Python.3.' + $maxMinor
    $pyApp.Name = 'Python 3.' + $maxMinor + ' (latest)'
} else {
    $pyApp.Id = 'Python.Python.3.13'
    $pyApp.Name = 'Python 3.13'
}

Update-InstalledStatus

$cats = $apps | ForEach-Object { $_.Cat } | Select-Object -Unique

while ($true) {
    Clear-Host
    Write-Host ''
    Write-Host '  ==================================================' -ForegroundColor Cyan
    Write-Host '     AutoApps  -  your apps, one menu, latest versions' -ForegroundColor Cyan
    Write-Host '  ==================================================' -ForegroundColor Cyan
    foreach ($cat in $cats) {
        Write-Host ''
        Write-Host ('  -- {0} --' -f $cat) -ForegroundColor Magenta
        for ($i = 0; $i -lt $apps.Count; $i++) {
            $app = $apps[$i]
            if ($app.Cat -ne $cat) { continue }
            $mark = if ($app.Installed) { 'x' } else { ' ' }
            $color = if ($app.Installed) { 'Green' } else { 'White' }
            Write-Host ('   {0,2}. [{1}]  {2}' -f ($i + 1), $mark, $app.Name) -ForegroundColor $color
        }
    }
    Write-Host ''
    Write-Host '   [x] installed    [ ] not installed' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '    A. Install all missing apps' -ForegroundColor Yellow
    Write-Host '    U. Update all installed apps' -ForegroundColor Yellow
    Write-Host '    R. Remove installed apps' -ForegroundColor Red
    Write-Host '    0. Exit' -ForegroundColor DarkGray
    Write-Host ''
    $choice = (Read-Host '  Numbers (e.g. 1 3 5), A - install missing, U - update installed, R - remove, 0 - exit').Trim()

    if ($choice -eq '0') { exit 0 }

    $action = 'auto'
    $selected = @()
    if ($choice -match '^(a|all)$') {
        for ($i = 0; $i -lt $apps.Count; $i++) {
            if (-not $apps[$i].Installed) { $selected += $i }
        }
        if ($selected.Count -eq 0) {
            Write-Host '  All apps are already installed. Use U to update them.' -ForegroundColor Green
            Read-Host '  Press Enter to continue'
            continue
        }
    } elseif ($choice -match '^(u|update)$') {
        for ($i = 0; $i -lt $apps.Count; $i++) {
            if ($apps[$i].Installed) { $selected += $i }
        }
        if ($selected.Count -eq 0) {
            Write-Host '  No installed apps to update yet.' -ForegroundColor Yellow
            Read-Host '  Press Enter to continue'
            continue
        }
    } elseif ($choice -match '^(r|remove)$') {
        $installedIdx = @()
        for ($i = 0; $i -lt $apps.Count; $i++) {
            if ($apps[$i].Installed) { $installedIdx += $i }
        }
        if ($installedIdx.Count -eq 0) {
            Write-Host '  No installed apps to remove.' -ForegroundColor Yellow
            Read-Host '  Press Enter to continue'
            continue
        }
        Write-Host '  Installed apps:' -ForegroundColor Cyan
        foreach ($i in $installedIdx) {
            Write-Host ('   {0,2}. {1}' -f ($i + 1), $apps[$i].Name) -ForegroundColor Green
        }
        $pick = (Read-Host '  Numbers to remove (e.g. 8 12), 0 - cancel').Trim()
        if ($pick -eq '0') { continue }
        $selected = Parse-Numbers $pick $apps.Count
        if ($null -eq $selected) {
            Read-Host '  Press Enter and try again'
            continue
        }
        $selected = @($selected | Where-Object { $apps[$_].Installed })
        if ($selected.Count -eq 0) {
            Write-Host '  None of the picked apps is installed.' -ForegroundColor Yellow
            Read-Host '  Press Enter to continue'
            continue
        }
        Write-Host ('  About to remove: ' + (($selected | ForEach-Object { $apps[$_].Name }) -join ', ')) -ForegroundColor Red
        $confirm = (Read-Host '  Type YES to confirm removal').Trim()
        if ($confirm -ne 'YES') {
            Write-Host '  Cancelled.' -ForegroundColor Yellow
            Read-Host '  Press Enter to continue'
            continue
        }
        $action = 'remove'
    } else {
        $selected = Parse-Numbers $choice $apps.Count
        if ($null -eq $selected) {
            Read-Host '  Press Enter and try again'
            continue
        }
    }

    $ok = @()
    $failed = @()
    foreach ($idx in $selected) {
        $app = $apps[$idx]
        Write-Host ''
        if ($action -eq 'remove') {
            Write-Host ('  >>> Removing {0}...' -f $app.Name) -ForegroundColor Red
            winget uninstall --id $app.Id -e --silent --output-locale en-US
            if ($LASTEXITCODE -eq 0) {
                $ok += ('{0} (removed)' -f $app.Name)
            } else {
                $failed += $app.Name
                Write-Host ('  Remove failed: {0} (exit code {1})' -f $app.Name, $LASTEXITCODE) -ForegroundColor Yellow
            }
        } elseif ($app.Installed) {
            Write-Host ('  >>> {0}: already installed, updating to latest...' -f $app.Name) -ForegroundColor Cyan
            winget upgrade --id $app.Id -e --silent --include-unknown --output-locale en-US --accept-package-agreements --accept-source-agreements
            $code = $LASTEXITCODE
            if ($code -eq 0) {
                $ok += ('{0} (updated)' -f $app.Name)
            } elseif ($code -eq $NO_UPGRADE) {
                $ok += ('{0} (already latest)' -f $app.Name)
            } else {
                $failed += $app.Name
                Write-Host ('  Update failed: {0} (exit code {1})' -f $app.Name, $code) -ForegroundColor Yellow
            }
        } else {
            Write-Host ('  >>> Installing {0} (latest version)...' -f $app.Name) -ForegroundColor Cyan
            winget install --id $app.Id -e --silent --output-locale en-US --accept-package-agreements --accept-source-agreements
            if ($LASTEXITCODE -eq 0) {
                $ok += ('{0} (installed)' -f $app.Name)
            } else {
                $failed += $app.Name
                Write-Host ('  Install failed: {0} (exit code {1})' -f $app.Name, $LASTEXITCODE) -ForegroundColor Yellow
            }
        }
    }

    Update-InstalledStatus
    Write-Host ''
    Write-Host '  -------------------- SUMMARY --------------------' -ForegroundColor Cyan
    if ($ok.Count -gt 0) {
        foreach ($line in $ok) { Write-Host ('   [x] ' + $line) -ForegroundColor Green }
    }
    if ($failed.Count -gt 0) {
        foreach ($line in $failed) { Write-Host ('   [!] ' + $line) -ForegroundColor Yellow }
    }
    if ($ok.Count -eq 0 -and $failed.Count -eq 0) {
        Write-Host '   Nothing was selected.' -ForegroundColor DarkGray
    }
    Write-Host ''
    $again = (Read-Host '  Enter - back to menu, 0 - exit').Trim()
    if ($again -eq '0') { exit 0 }
}
