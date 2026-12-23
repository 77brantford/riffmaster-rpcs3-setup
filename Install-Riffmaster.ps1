# Riffmaster (Xbox) + RPCS3 + Rock Band 3 Deluxe setup
# Run via "Install Riffmaster Setup.bat" (it handles admin + execution policy).

$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'   # makes Invoke-WebRequest much faster on PS 5.1
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Here  = Split-Path -Parent $MyInvocation.MyCommand.Path
$Files = Join-Path $Here 'files'
$Temp  = Join-Path $env:TEMP 'RiffmasterSetup'
New-Item -ItemType Directory -Force -Path $Temp | Out-Null
Add-Type -AssemblyName System.Windows.Forms

$RB3_ID = 'BLUS30463'

function Say($msg, $color = 'Gray') { Write-Host $msg -ForegroundColor $color }
function Step($msg) { Write-Host ''; Write-Host "== $msg ==" -ForegroundColor Cyan }
function Ok($msg)   { Say "  [OK] $msg" Green }
function Warn($msg) { Say "  [!]  $msg" Yellow }
function AskYes($q) {
    $a = Read-Host "  $q [Y/n]"
    return ($a -eq '' -or $a -match '^[yY]')
}

function Get-LatestAsset($repo, [string[]]$patterns) {
    try {
        $rel = Invoke-RestMethod -UseBasicParsing -Headers @{ 'User-Agent' = 'RiffmasterSetup' } `
               -Uri "https://api.github.com/repos/$repo/releases/latest"
        foreach ($p in $patterns) {
            $a = $rel.assets | Where-Object { $_.name -like $p } | Select-Object -First 1
            if ($a) { return $a }
        }
    } catch { Warn "Couldn't reach GitHub for $repo ($($_.Exception.Message))" }
    return $null
}

function Download($url, $name) {
    $out = Join-Path $Temp $name
    Say "  Downloading $name ..."
    Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $out
    return $out
}

Clear-Host
Say '=============================================' Magenta
Say '  Rock Band 3 Deluxe - Riffmaster (Xbox) Setup' Magenta
Say '=============================================' Magenta
Say 'This sets up: ViGEmBus, RB4InstrumentMapper, RPCS3 guitar'
Say 'controls, the RB3 game settings, and a desktop launcher.'

# ---------------------------------------------------------------- 1. RPCS3
Step '1/6  Finding your RPCS3 folder'

$desktop = [Environment]::GetFolderPath('Desktop')
$roots = @(
    (Split-Path -Parent $Here),
    (Join-Path $desktop 'Rock Band'),
    $desktop,
    (Join-Path $env:USERPROFILE 'Downloads'),
    [Environment]::GetFolderPath('MyDocuments'),
    $env:USERPROFILE
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -Unique

$found = New-Object System.Collections.Generic.List[string]
foreach ($r in $roots) {
    Get-ChildItem -Path $r -Filter 'rpcs3.exe' -Recurse -Depth 3 -File -ErrorAction SilentlyContinue |
        Where-Object { $_.DirectoryName -notmatch '\\rpcs3_old$' } |
        ForEach-Object { if (-not $found.Contains($_.DirectoryName)) { $found.Add($_.DirectoryName) } }
}
# Common spots on every fixed drive (C:\RPCS3, D:\Emulators\RPCS3, ...)
foreach ($d in (Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Free -ne $null })) {
    foreach ($sub in 'RPCS3', 'Emulators', 'Games', 'Rock Band') {
        $p = Join-Path $d.Root $sub
        if (Test-Path $p) {
            Get-ChildItem -Path $p -Filter 'rpcs3.exe' -Recurse -Depth 2 -File -ErrorAction SilentlyContinue |
                Where-Object { $_.DirectoryName -notmatch '\\rpcs3_old$' } |
                ForEach-Object { if (-not $found.Contains($_.DirectoryName)) { $found.Add($_.DirectoryName) } }
        }
    }
}

$Rpcs3 = $null
if ($found.Count -eq 1) {
    Say "  Found: $($found[0])"
    if (AskYes 'Use this RPCS3 folder?') { $Rpcs3 = $found[0] }
} elseif ($found.Count -gt 1) {
    Say '  Found more than one RPCS3:'
    for ($i = 0; $i -lt $found.Count; $i++) { Say "    [$($i+1)] $($found[$i])" }
    $pick = Read-Host '  Type a number (or press Enter to browse)'
    if ($pick -match '^\d+$' -and [int]$pick -ge 1 -and [int]$pick -le $found.Count) { $Rpcs3 = $found[[int]$pick - 1] }
} else {
    Warn "Couldn't find RPCS3 automatically."
}

while (-not $Rpcs3) {
    Say '  A folder picker is opening - choose the folder that contains rpcs3.exe.'
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = 'Select your RPCS3 folder (the one with rpcs3.exe in it)'
    $dlg.ShowNewFolderButton = $false
    $top = New-Object System.Windows.Forms.Form -Property @{ TopMost = $true }
    if ($dlg.ShowDialog($top) -ne 'OK') {
        if (-not (AskYes "No folder chosen. Try again? (N quits)")) { exit 1 }
        continue
    }
    if (Test-Path (Join-Path $dlg.SelectedPath 'rpcs3.exe')) { $Rpcs3 = $dlg.SelectedPath }
    else { Warn "rpcs3.exe isn't in $($dlg.SelectedPath). Pick the folder that has rpcs3.exe." }
}
Ok "RPCS3: $Rpcs3"
$RockBandDir = Split-Path -Parent $Rpcs3   # where the launcher goes (like Desktop\Rock Band)

# ---------------------------------------------------------------- 2. ViGEmBus
Step '2/6  ViGEmBus driver (needed for RPCS3 mode)'
$vigem = Get-Service -Name 'ViGEmBus' -ErrorAction SilentlyContinue
if ($vigem) {
    Ok 'ViGEmBus is already installed.'
} else {
    Warn 'ViGEmBus is not installed.'
    if (AskYes 'Download and install it from GitHub now?') {
        $a = Get-LatestAsset 'nefarius/ViGEmBus' @('ViGEmBus_*.exe', '*.exe', '*.msi')
        $url  = if ($a) { $a.browser_download_url } else { 'https://github.com/nefarius/ViGEmBus/releases/download/v1.22.0/ViGEmBus_1.22.0_x64_x86_arm64.exe' }
        $name = if ($a) { $a.name } else { 'ViGEmBus_setup.exe' }
        try {
            $exe = Download $url $name
            Say '  The ViGEmBus installer is opening - click through it, then come back here.'
            Start-Process -FilePath $exe -Wait
        } catch {
            Warn "Download failed. Opening the ViGEmBus page so you can grab it manually."
            Start-Process 'https://github.com/nefarius/ViGEmBus/releases/latest'
            Read-Host '  Press Enter once ViGEmBus is installed'
        }
        if (Get-Service -Name 'ViGEmBus' -ErrorAction SilentlyContinue) { Ok 'ViGEmBus installed.' }
        else { Warn 'ViGEmBus still not detected. A reboot may be needed - re-run this setup afterwards if the guitar is not seen.' }
    }
}

# ---------------------------------------------------------------- 3. RB4InstrumentMapper
Step '3/6  RB4InstrumentMapper (talks to the Riffmaster)'

function Find-Mapper {
    $c = @("$env:ProgramFiles\RB4InstrumentMapper", "${env:ProgramFiles(x86)}\RB4InstrumentMapper")
    foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
                   'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
                   'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*') {
        Get-ItemProperty $k -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -like '*RB4InstrumentMapper*' -and $_.InstallLocation } |
            ForEach-Object { $c += $_.InstallLocation.TrimEnd('\') }
    }
    foreach ($p in $c) { if ($p -and (Test-Path (Join-Path $p 'RB4InstrumentMapper.exe'))) { return $p } }
    return $null
}

$MapDir = Find-Mapper
if ($MapDir) {
    Ok "Found at $MapDir"
} else {
    Warn 'RB4InstrumentMapper is not installed.'
    if (AskYes 'Download and install the latest version from GitHub now?') {
        $a = Get-LatestAsset 'TheNathannator/RB4InstrumentMapper' @('*.msi', '*Setup*.exe', '*Installer*.exe', '*.exe', '*.zip')
        if ($a) {
            try {
                $f = Download $a.browser_download_url $a.name
                switch -Wildcard ($a.name) {
                    '*.msi' { Say '  Installing...'; Start-Process msiexec.exe -ArgumentList "/i `"$f`" /passive" -Wait }
                    '*.exe' { Say '  The installer is opening - click through it.'; Start-Process -FilePath $f -Wait }
                    '*.zip' {
                        $dest = "$env:ProgramFiles\RB4InstrumentMapper"
                        New-Item -ItemType Directory -Force -Path $dest | Out-Null
                        Expand-Archive -Path $f -DestinationPath $dest -Force
                        # If the zip had a top-level folder, flatten it
                        $inner = Get-ChildItem $dest -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'RB4InstrumentMapper.exe') } | Select-Object -First 1
                        if ($inner -and -not (Test-Path (Join-Path $dest 'RB4InstrumentMapper.exe'))) {
                            Get-ChildItem $inner.FullName | Move-Item -Destination $dest -Force
                        }
                    }
                }
            } catch { Warn "Install failed: $($_.Exception.Message)" }
        }
        $MapDir = Find-Mapper
        if (-not $MapDir) {
            Warn 'Opening the RB4InstrumentMapper download page - install it, then come back.'
            Start-Process 'https://github.com/TheNathannator/RB4InstrumentMapper/releases/latest'
            Read-Host '  Press Enter once it is installed'
            $MapDir = Find-Mapper
        }
    }
    if ($MapDir) { Ok "Installed at $MapDir" } else { Warn 'Mapper still not found - the launcher will tell you if it is missing.' }
}

# ---------------------------------------------------------------- 3b. Microsoft GameInput add-on
Step '3b   Removing the Microsoft GameInput add-on (it breaks the Riffmaster mapper)'
$fixPs = Join-Path $Files 'Fix-GameInput.ps1'
$giInstalled = (Test-Path (Join-Path $env:SystemRoot 'System32\gameinputredist.dll')) -or
    [bool](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
                          'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
           Where-Object { $_.DisplayName -like 'Microsoft GameInput*' })
if (-not $giInstalled) {
    Ok 'Not installed - nothing to do.'
} elseif (Test-Path $fixPs) {
    & $fixPs
} else {
    Warn "Fix-GameInput.ps1 is missing from $Files - the launcher will remove it on first run instead."
}

# ---------------------------------------------------------------- 4. RPCS3 configs
Step '4/6  Applying Riffmaster controls + RB3 settings to RPCS3'
$cfg    = Join-Path $Rpcs3 'config'
$backup = Join-Path $cfg ("riffmaster-backup-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$targets = @(
    @{ src = 'Default.yml';                       dst = 'input_configs\global\Default.yml' },
    @{ src = 'active_input_configurations.yml';   dst = 'input_configs\active_input_configurations.yml' },
    @{ src = "config_$RB3_ID.yml";                dst = "custom_configs\config_$RB3_ID.yml" }
)
foreach ($t in $targets) {
    $dst = Join-Path $cfg $t.dst
    New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
    if (Test-Path $dst) {
        $b = Join-Path $backup $t.dst
        New-Item -ItemType Directory -Force -Path (Split-Path $b) | Out-Null
        Copy-Item $dst $b -Force
    }
    Copy-Item (Join-Path $Files $t.src) $dst -Force
    Ok $t.dst
}
if (Test-Path $backup) { Say "  Old files backed up to: $backup" }
Say '  Player 1 = XInput Pad #1 as a Guitar Hero guitar (the mapper''s virtual guitar).'
Say '  Overdrive: View button, tilt, or D-pad Left/Right.'

# ---------------------------------------------------------------- 5. Rock Band 3 / Deluxe
Step '5/6  Checking Rock Band 3 + Deluxe'

# Find the RB3 disc folder (PS3_GAME\PARAM.SFO with BLUS30463) near RPCS3
$disc = $null
foreach ($r in @($RockBandDir, (Join-Path $RockBandDir 'Games'), (Join-Path $Rpcs3 'games'))) {
    if (-not (Test-Path $r)) { continue }
    $sfo = Get-ChildItem -Path $r -Filter 'PARAM.SFO' -Recurse -Depth 3 -File -ErrorAction SilentlyContinue |
           Where-Object { $_.Directory.Name -eq 'PS3_GAME' -and
                          (Test-Path (Join-Path $_.Directory.Parent.FullName 'PS3_DISC.SFB')) -and
                          ([IO.File]::ReadAllText($_.FullName) -match $RB3_ID) } |
           Select-Object -First 1
    if ($sfo) { $disc = $sfo.Directory.Parent.FullName; break }
}

$gamesYml = Join-Path $cfg 'games.yml'
if ($disc) {
    Ok "RB3 disc files: $disc"
    $line  = "${RB3_ID}: " + ($disc -replace '\\', '/') + '/'
    $lines = @()
    if (Test-Path $gamesYml) { $lines = @(Get-Content $gamesYml | Where-Object { $_ -notmatch "^$RB3_ID\s*:" -and $_.Trim() -ne '' }) }
    $lines += $line
    [IO.File]::WriteAllText($gamesYml, (($lines -join "`n") + "`n"), (New-Object Text.UTF8Encoding $false))
    Ok 'RPCS3 game list now points at it (games.yml).'
} else {
    Warn "Couldn't find the Rock Band 3 disc folder. In RPCS3 use File > Add Games and pick it."
}

if (Test-Path (Join-Path $Rpcs3 "dev_hdd0\game\$RB3_ID\USRDIR")) {
    Ok 'RB3 update/Deluxe data is installed in RPCS3.'
} else {
    $pkg = Get-ChildItem -Path $RockBandDir -Filter '*RB3DX*.pkg' -Recurse -Depth 3 -File -ErrorAction SilentlyContinue | Select-Object -First 1
    Warn 'Rock Band 3 Deluxe is not installed in RPCS3 yet.'
    if ($pkg) { Say "  Install it in RPCS3 with File > Install Packages, and pick:`n    $($pkg.FullName)" }
    else      { Say '  Download the RB3DX PS3 .pkg and install it in RPCS3 with File > Install Packages.' }
}

# ---------------------------------------------------------------- 6. Launcher + shortcut
Step '6/6  Launcher and desktop shortcut'
$bat = Join-Path $RockBandDir 'Play Rock Band (Riffmaster).bat'
$tpl = [IO.File]::ReadAllText((Join-Path $Files 'Play Rock Band (Riffmaster).bat'))
$tpl = $tpl.Replace('__RPCS3DIR__', $Rpcs3)
$tpl = $tpl.Replace('__MAPDIR__', $(if ($MapDir) { $MapDir } else { "$env:ProgramFiles\RB4InstrumentMapper" }))
$tpl = $tpl -replace "`r?`n", "`r`n"
[IO.File]::WriteAllText($bat, $tpl, [Text.Encoding]::Default)
Ok "Launcher: $bat"

# The launcher re-runs this if a game or the Xbox app reinstalls Microsoft GameInput
if (Test-Path $fixPs) { Copy-Item $fixPs (Join-Path $RockBandDir 'Fix-GameInput.ps1') -Force; Ok 'Fix-GameInput.ps1 copied next to the launcher' }

$ico = Join-Path $RockBandDir 'Games\RB3DX-PS3\256x256.ico'
if (-not (Test-Path $ico)) {
    $ico = (Join-Path $Rpcs3 'rpcs3.exe') + ',0'   # fall back to RPCS3's own icon
}
$lnkPath = Join-Path $desktop 'RB3 Deluxe (Riffmaster).lnk'
$sh  = New-Object -ComObject WScript.Shell
$lnk = $sh.CreateShortcut($lnkPath)
$lnk.TargetPath       = $bat
$lnk.WorkingDirectory = $RockBandDir
$lnk.IconLocation     = $ico
$lnk.Description      = 'Rock Band 3 Deluxe with the Riffmaster'
$lnk.Save()
Ok "Desktop shortcut: $lnkPath"

# ---------------------------------------------------------------- Done
Write-Host ''
Say '=============================================' Magenta
Say '  All set!' Green
Say '=============================================' Magenta
Say '  Plug in the Riffmaster dongle / turn the guitar on, then use the'
Say '  "RB3 Deluxe (Riffmaster)" shortcut on your desktop. It starts the mapper,'
Say '  waits for the guitar, then opens RPCS3 - nothing to click in the mapper.'
Say '  If Windows was just set up, restart the PC once before playing.'
Write-Host ''
if (AskYes 'Launch Rock Band now?') { Start-Process -FilePath $bat -WorkingDirectory $RockBandDir }
