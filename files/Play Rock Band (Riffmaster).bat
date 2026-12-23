@echo off
setlocal
rem Play Rock Band (Riffmaster)
rem 0. Removes the Microsoft GameInput add-on if it's installed (it breaks the mapper)
rem 1. Closes any old copy of the mapper so only one is running
rem 2. Starts the mapper (RPCS3 mode) and WAITS until its virtual guitar actually exists
rem 3. Makes sure RPCS3 has the guitar set as a Guitar Hero guitar, with Overdrive (Select)
rem    on View, tilt, and D-pad Left/Right
rem 4. Only then starts RPCS3, and closes the mapper when RPCS3 closes

title Rock Band 3 Deluxe - Riffmaster
cd /d "%~dp0"

rem --- Find RPCS3 in this folder, even if the folder name changes after an update ---
set "RPCS3DIR="
for /d %%D in ("%~dp0rpcs3*") do if exist "%%D\rpcs3.exe" set "RPCS3DIR=%%D"
if not defined RPCS3DIR goto no_rpcs3

rem --- Find the command-line mapper ---
set "CLI="
if exist "C:\Program Files\RB4InstrumentMapper\RB4InstrumentMapper.CLI.exe" set "CLI=C:\Program Files\RB4InstrumentMapper\RB4InstrumentMapper.CLI.exe"
if not defined CLI if exist "C:\Program Files (x86)\RB4InstrumentMapper\RB4InstrumentMapper.CLI.exe" set "CLI=C:\Program Files (x86)\RB4InstrumentMapper\RB4InstrumentMapper.CLI.exe"
if not defined CLI goto no_mapper

rem --- The "Microsoft GameInput" add-on breaks the Riffmaster mapper (buttons never reach RPCS3).
rem     If a game or the Xbox app has (re)installed it, remove it first. Asks for admin (click Yes).
set "FIXPS=%~dp0Fix-GameInput.ps1"
set "NEEDFIX="
if exist "%SystemRoot%\System32\gameinputredist.dll" set "NEEDFIX=1"
reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall" /s /f "Microsoft GameInput" /d >nul 2>&1 && set "NEEDFIX=1"
if defined NEEDFIX if exist "%FIXPS%" (
    echo.
    echo   The Microsoft GameInput add-on is installed - it stops the Riffmaster from working.
    echo   Removing it now. Click YES on the admin prompt.
    taskkill /im RB4InstrumentMapper.exe /f >nul 2>&1
    taskkill /im RB4InstrumentMapper.CLI.exe /f >nul 2>&1
    powershell -NoProfile -Command "Start-Process -FilePath powershell.exe -Verb RunAs -Wait -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File ' + [char]34 + $env:FIXPS + [char]34)"
)

set "LOG=%TEMP%\riffmaster_mapper_out.txt"
set "ERRLOG=%TEMP%\riffmaster_mapper_err.txt"

:start_mapper
rem --- Close any mapper that's already open (a second copy makes a second fake guitar) ---
taskkill /im RB4InstrumentMapper.exe /f >nul 2>&1
taskkill /im RB4InstrumentMapper.CLI.exe /f >nul 2>&1
timeout /t 2 /nobreak >nul
del "%LOG%" "%ERRLOG%" >nul 2>&1

cls
echo.
echo  ================================================
echo   Rock Band 3 Deluxe - Riffmaster
echo  ================================================
echo.
echo   Plug in the Riffmaster dongle and turn the guitar on.
echo   Waiting for the guitar...  ^(up to 2 minutes^)
echo.

rem How many Xbox 360 pads exist before the mapper makes its virtual guitar
call :count_pads
set "PADS_BEFORE=%PADS%"

rem Start the mapper hidden, with its output going to text files
powershell -NoProfile -Command "Start-Process -FilePath $env:CLI -ArgumentList '--mode','rpcs3' -RedirectStandardOutput $env:LOG -RedirectStandardError $env:ERRLOG -WindowStyle Hidden"

set /a WAITED=0
:wait_loop
timeout /t 1 /nobreak >nul
set /a WAITED+=1

if exist "%LOG%" findstr /i /c:"All input backends failed" /c:"Failed to initialize ViGEmBus" /c:"UNHANDLED EXCEPTION" "%LOG%" >nul && goto mapper_error
if exist "%ERRLOG%" findstr /i /c:"Exception" "%ERRLOG%" >nul && goto mapper_error
if %WAITED% LSS 3 goto check_pads
tasklist /fo csv /nh /fi "imagename eq RB4InstrumentMapper.CLI.exe" | find /i "RB4InstrumentMapper.CLI.exe" >nul || goto mapper_error

:check_pads
rem The mapper creates a virtual guitar as soon as it sees the Riffmaster. That's the signal.
call :count_pads
if %PADS% GTR %PADS_BEFORE% goto guitar_ready
if %WAITED% GEQ 120 goto no_guitar
goto wait_loop

:guitar_ready
echo   Guitar connected! Starting Rock Band...
rem --- Make sure RPCS3 presents the guitar as a Guitar Hero guitar (Harmonix VID 4794 / PID 256).
rem     Fixes it if an RPCS3 update or the Pads screen switched it to Rock Band (PID 512).
powershell -NoProfile -Command "Get-ChildItem -LiteralPath (Join-Path $env:RPCS3DIR 'config\input_configs') -Recurse -Filter *.yml -ErrorAction SilentlyContinue | ForEach-Object { $t=[IO.File]::ReadAllText($_.FullName); $n=$t -replace '(Vendor ID: 4794\r?\n\s*Product ID: )512','${1}256'; $n=$n -replace '(?m)^([ \t]+Select: )(Back|\x22Back\x22)(?=\r?$)',('${1}' + [char]34 + 'Back,RB,Left,Right' + [char]34); $n=$n -replace '(Handler: XInput\r?\n\s*Device: \x22?XInput Pad #1\x22?\r?\n\s*Config:(?:\r?\n.*?)*?\s*)Square: X(\r?\n\s*Cross: A\r?\n\s*Circle: B\r?\n\s*)Triangle: Y','${1}Square: Y${2}Triangle: X'; if ($n -ne $t) { [IO.File]::WriteAllText($_.FullName,$n); Write-Host '  (guitar settings restored: Guitar Hero type, Overdrive on tilt and D-pad)' } }"
echo   ^(leave this window open - it closes the mapper when you quit RPCS3^)
timeout /t 2 /nobreak >nul
pushd "%RPCS3DIR%"
start "" /wait rpcs3.exe
popd
taskkill /im RB4InstrumentMapper.CLI.exe /f >nul 2>&1
exit /b 0

:no_guitar
taskkill /im RB4InstrumentMapper.CLI.exe /f >nul 2>&1
echo.
echo   The guitar wasn't found.
echo   - Is the dongle plugged in? Try a different USB port ^(not a hub^).
echo   - Turn the guitar off and on, and wait for its light to stay solid.
echo.
choice /c RQ /n /m "  Press R to try again, or Q to quit: "
if errorlevel 2 exit /b 1
goto start_mapper

:mapper_error
taskkill /im RB4InstrumentMapper.CLI.exe /f >nul 2>&1
echo.
echo   The mapper hit an error. Last lines of its output:
echo   ------------------------------------------------
powershell -NoProfile -Command "Get-Content -LiteralPath $env:LOG,$env:ERRLOG -ErrorAction SilentlyContinue | Select-Object -Last 10"
echo   ------------------------------------------------
echo   If it mentions ViGEmBus, run "Install Riffmaster Setup.bat" again.
echo.
choice /c RQ /n /m "  Press R to try again, or Q to quit: "
if errorlevel 2 exit /b 1
goto start_mapper

:count_pads
set "PADS=0"
for /f %%N in ('powershell -NoProfile -Command "@(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue | Where-Object { $_.Service -eq 'xusb22' -or $_.PNPDeviceID -like 'USB\VID_045E&PID_028E*' }).Count"') do set "PADS=%%N"
exit /b 0

:no_rpcs3
echo Could not find rpcs3.exe in an "rpcs3..." folder inside:
echo   %~dp0
pause
exit /b 1

:no_mapper
echo Could not find RB4InstrumentMapper.CLI.exe.
echo Run "Install Riffmaster Setup.bat" again to install it.
pause
exit /b 1
