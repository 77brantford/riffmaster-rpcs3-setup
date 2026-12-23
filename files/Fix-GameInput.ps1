# Fix-GameInput.ps1
# Removes the "Microsoft GameInput" add-on (redistributable). When it's installed, RB4InstrumentMapper
# sees the Riffmaster's buttons but its virtual guitar sends nothing to RPCS3
# (RB4InstrumentMapper GitHub issues #67 / #71 / #79).
# Windows' own built-in GameInput keeps working; only the add-on is removed.
# Run by "Play Rock Band (Riffmaster).bat" (it asks for admin), or right-click > Run with PowerShell as admin.

$ErrorActionPreference = 'Continue'
Write-Host ''
Write-Host '  Removing the Microsoft GameInput add-on (it stops the Riffmaster mapper from working)...' -ForegroundColor Cyan

# The mapper must not be running while GameInput changes
Get-Process -Name 'RB4InstrumentMapper', 'RB4InstrumentMapper.CLI' -ErrorAction SilentlyContinue | Stop-Process -Force

# Uninstall every "Microsoft GameInput" entry
$keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
$apps = @(Get-ItemProperty $keys -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like 'Microsoft GameInput*' })
if ($apps.Count -eq 0) { Write-Host '  Microsoft GameInput is not in the installed apps list.' }
foreach ($a in $apps) {
    Write-Host "  Uninstalling: $($a.DisplayName) $($a.DisplayVersion)"
    if ($a.PSChildName -match '^\{[0-9A-Fa-f\-]+\}$') {
        $p = Start-Process msiexec.exe -ArgumentList "/x $($a.PSChildName) /qn /norestart" -Wait -PassThru
        Write-Host "    msiexec exit code: $($p.ExitCode)"
    } elseif ($a.UninstallString) {
        $p = Start-Process cmd.exe -ArgumentList "/c $($a.UninstallString) /qn /norestart" -Wait -PassThru
        Write-Host "    uninstall exit code: $($p.ExitCode)"
    }
}

# Stop the add-on's service if it's still around; make sure Windows' own GameInput service runs
Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like 'GameInput Redist*' } | ForEach-Object {
    Write-Host "  Stopping service: $($_.DisplayName)"
    Stop-Service -InputObject $_ -Force -ErrorAction SilentlyContinue
}
Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'GameInputSvc' -or $_.DisplayName -eq 'GameInput Service' } | ForEach-Object {
    if ($_.Status -ne 'Running') { Start-Service -InputObject $_ -ErrorAction SilentlyContinue }
}

$redist = Join-Path $env:SystemRoot 'System32\gameinputredist.dll'
if (Test-Path $redist) {
    Write-Host '  [!] gameinputredist.dll is still in System32. A restart of the PC may be needed.' -ForegroundColor Yellow
} else {
    Write-Host '  [OK] Microsoft GameInput add-on removed.' -ForegroundColor Green
}
Start-Sleep -Seconds 3
