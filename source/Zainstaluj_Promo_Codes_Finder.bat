@echo off
chcp 65001 >nul
setlocal DisableDelayedExpansion
title Instalator Promo Codes Finder 2.2.5

set "APP_DIR=%LocalAppData%\Promo Codes Finder"
set "SRC_EXE=%~dp0build\Promo Codes Finder 2.2.5.exe"
set "SRC_AHK=%~dp0Promo Codes Finder 2.2.5.ahk"
set "FOLDER_NAME=Promo Codes Finder Updates"
set "UPDATE_DIR=%USERPROFILE%\Downloads\%FOLDER_NAME%"
set "REG_KEY=HKCU\Software\Promo_Codes_Finder"

for /f "tokens=2*" %%A in ('reg query "%REG_KEY%" /v "FolderAktualizacji" 2^>nul') do (
    if /I "%%A"=="REG_SZ" if not "%%B"=="" set "UPDATE_DIR=%%B"
)

echo ============================================================
echo   Instalator Promo Codes Finder 2.2.5
echo ============================================================
echo.

if not exist "%APP_DIR%" mkdir "%APP_DIR%"

echo Zamykanie ewentualnej dzialajacej instancji...
taskkill /F /FI "WINDOWTITLE eq Promo Codes Finder*" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object { (($_.Name -match '^(Promo Codes Finder|AutoHotkey).*\.exe$' -and $_.CommandLine -match 'Promo Codes Finder|\.pcf_core\.ahk') -or ($_.CommandLine -match 'PCF_(?:Verify|Harvest)_')) -and $_.ProcessId -ne $PID } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }" >nul 2>&1

del /F /Q "%APP_DIR%\Promo Codes Finder *.ahk" >nul 2>&1
del /F /Q "%APP_DIR%\Promo Codes Finder *.exe" >nul 2>&1
del /F /Q "%APP_DIR%\Odinstaluj_Promo_Codes_Finder.bat" >nul 2>&1
del /F /Q "%APP_DIR%\Ustaw_Folder_Update.bat" >nul 2>&1
del /F /Q /A:H "%APP_DIR%\.pcf_core.ahk" >nul 2>&1
del /F /Q "%APP_DIR%\.pcf_core.ahk" >nul 2>&1
del /F /Q /A:H "%USERPROFILE%\Desktop\.pcf_core.ahk" >nul 2>&1
del /F /Q "%USERPROFILE%\Desktop\.pcf_core.ahk" >nul 2>&1
del /F /Q /A:H "%~dp0.pcf_core.ahk" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "foreach ($p in @(([Environment]::GetFolderPath('Desktop') + '\.pcf_core.ahk'), ($env:LOCALAPPDATA + '\Promo Codes Finder\.pcf_core.ahk'))) { if (Test-Path -LiteralPath $p) { attrib -h -s $p 2>$null; Remove-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue } }" >nul 2>&1

set "IS_EXE=0"
if exist "%SRC_EXE%" (
    echo Kopiowanie "Promo Codes Finder 2.2.5.exe" do %APP_DIR%...
    copy /Y "%SRC_EXE%" "%APP_DIR%\Promo Codes Finder 2.2.5.exe" >nul
    if errorlevel 1 (
        echo [BLAD] Nie udalo sie skopiowac "Promo Codes Finder 2.2.5.exe" ^(plik moze byc zablokowany^).
        pause
        exit /b 1
    )
    set "TARGET=%APP_DIR%\Promo Codes Finder 2.2.5.exe"
    set "IS_EXE=1"
) else if exist "%SRC_AHK%" (
    echo Brak skompilowanego EXE - instalacja wersji AHK do %APP_DIR%...
    copy /Y "%SRC_AHK%" "%APP_DIR%\Promo Codes Finder 2.2.5.ahk" >nul
    if errorlevel 1 (
        echo [BLAD] Nie udalo sie skopiowac pliku "Promo Codes Finder 2.2.5.ahk".
        pause
        exit /b 1
    )
    set "TARGET=%APP_DIR%\Promo Codes Finder 2.2.5.ahk"
) else (
    echo [BLAD] Nie znaleziono pliku aplikacji obok instalatora!
    pause
    exit /b 1
)

if exist "%~dp0promo_codes_finder.ico" copy /Y "%~dp0promo_codes_finder.ico" "%APP_DIR%\promo_codes_finder.ico" >nul 2>&1

echo.
echo Aktualny folder aktualizacji:
echo   %UPDATE_DIR%
echo Czy chcesz zmienic folder aktualizacji? [T/N, domyslnie N]
set "WYBOR="
set /p "WYBOR=> "
if /I "%WYBOR%"=="T" (
    set "PICKED="
    for /f "delims=" %%P in ('powershell -NoProfile -Sta -Command "Add-Type -AssemblyName System.Windows.Forms; $d = New-Object System.Windows.Forms.FolderBrowserDialog; $d.Description = 'Wybierz folder aktualizacji'; $d.ShowNewFolderButton = $true; if ($d.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8; Write-Output $d.SelectedPath }"') do (
        set "PICKED=%%P"
    )
    if defined PICKED call :ResolveUpdateDir
)

if not exist "%UPDATE_DIR%" mkdir "%UPDATE_DIR%" >nul 2>&1
reg add "%REG_KEY%" /v "FolderAktualizacji" /t REG_SZ /d "%UPDATE_DIR%" /f >nul
reg delete "%REG_KEY%" /v "GithubRepo" /f >nul 2>&1

echo Tworzenie skrotow na Pulpicie i w Menu Start...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$ws = New-Object -ComObject WScript.Shell; " ^
    "$t = $env:TARGET; $d = $env:APP_DIR; $ico = $d + '\promo_codes_finder.ico'; $hasIco = Test-Path -LiteralPath $ico; " ^
    "$isExe = $t.ToLower().EndsWith('.exe'); " ^
    "$ahk = ''; " ^
    "if (-not $isExe) { $regDir = ''; foreach ($rk in @('HKLM:\SOFTWARE\AutoHotkey', 'HKCU:\SOFTWARE\AutoHotkey')) { try { $id = (Get-ItemProperty -Path $rk -Name 'InstallDir' -ErrorAction SilentlyContinue).InstallDir; if ($id) { $regDir = $id.Trim([char]34, ' ', '\'); break } } catch {} }; $cands = @($env:ProgramFiles + '\AutoHotkey\v2\AutoHotkey64.exe', $env:LocalAppData + '\Programs\AutoHotkey\v2\AutoHotkey64.exe', ${env:ProgramFiles(x86)} + '\AutoHotkey\v2\AutoHotkey64.exe'); if ($regDir) { $cands += @($regDir + '\v2\AutoHotkey64.exe', $regDir + '\AutoHotkey64.exe') }; foreach ($p in $cands) { if ($p -and (Test-Path -LiteralPath $p)) { $ahk = $p; break } } }; " ^
    "$q = [char]34; " ^
    "$setSc = { param($path, $extraArg) $sc = $ws.CreateShortcut($path); if ($isExe) { $sc.TargetPath = $t; $sc.Arguments = $extraArg } elseif ($ahk -ne '') { $sc.TargetPath = $ahk; $sc.Arguments = $q + $t + $q + ($(if ($extraArg) { ' ' + $extraArg } else { '' })) } else { $sc.TargetPath = $t; $sc.Arguments = $extraArg }; $sc.WorkingDirectory = $d; if ($hasIco) { $sc.IconLocation = $ico } elseif ($isExe) { $sc.IconLocation = $t + ',0' }; $sc.Save() }; " ^
    "& $setSc ([Environment]::GetFolderPath('Desktop') + '\Promo Codes Finder.lnk') ''; " ^
    "$sm = [Environment]::GetFolderPath('Programs') + '\Promo Codes Finder'; New-Item -ItemType Directory -Force -Path $sm | Out-Null; " ^
    "& $setSc ($sm + '\Promo Codes Finder.lnk') ''; " ^
    "$st = [Environment]::GetFolderPath('Startup') + '\Promo_Codes_Finder.lnk'; " ^
    "$autoVal = 0; try { $rv = (Get-ItemProperty -Path 'HKCU:\Software\Promo_Codes_Finder' -Name 'Autostart' -ErrorAction SilentlyContinue).Autostart; if ($null -ne $rv) { $autoVal = [int]$rv } } catch {}; " ^
    "if ($autoVal -eq 1) { & $setSc $st '/tray' } else { Remove-Item -LiteralPath $st -Force -ErrorAction SilentlyContinue }"
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v "Promo_Codes_Finder" /f >nul 2>&1

echo.
echo [OK] Promo Codes Finder 2.2.5 zostal zainstalowany w:
echo      %APP_DIR%
echo [OK] Folder aktualizacji:
echo      %UPDATE_DIR%
echo.
echo Uruchamianie aplikacji...
if "%IS_EXE%"=="1" goto :LaunchDirect
set "AHK_REG_DIR="
for %%R in ("HKLM\SOFTWARE\AutoHotkey" "HKCU\SOFTWARE\AutoHotkey") do (
    if not defined AHK_REG_DIR (
        for /f "tokens=2*" %%A in ('reg query %%~R /v "InstallDir" 2^>nul') do (
            if /I "%%A"=="REG_SZ" if not "%%B"=="" set "AHK_REG_DIR=%%B"
        )
    )
)
if defined AHK_REG_DIR set "AHK_REG_DIR=%AHK_REG_DIR:"=%"
if defined AHK_REG_DIR if "%AHK_REG_DIR:~-1%"=="\" set "AHK_REG_DIR=%AHK_REG_DIR:~0,-1%"
set "AHK_RUN="
for %%A in (
    "%ProgramFiles%\AutoHotkey\v2\AutoHotkey64.exe"
    "%LocalAppData%\Programs\AutoHotkey\v2\AutoHotkey64.exe"
    "%ProgramFiles(x86)%\AutoHotkey\v2\AutoHotkey64.exe"
    "%AHK_REG_DIR%\v2\AutoHotkey64.exe"
    "%AHK_REG_DIR%\AutoHotkey64.exe"
) do (
    if not defined AHK_RUN if exist "%%~A" set "AHK_RUN=%%~A"
)
if defined AHK_RUN (
    start "" "%AHK_RUN%" "%TARGET%"
    goto :AfterLaunch
)
:LaunchDirect
start "" "%TARGET%"
:AfterLaunch
timeout /t 2 >nul
exit /b 0

:ResolveUpdateDir
if "%PICKED:~-1%"=="\" set "PICKED=%PICKED:~0,-1%"
if "%PICKED:~1%"==":" (
    set "UPDATE_DIR=%PICKED%\%FOLDER_NAME%"
    exit /b 0
)
for %%I in ("%PICKED%") do set "LAST_NAME=%%~nxI"
if /I "%LAST_NAME%"=="%FOLDER_NAME%" (
    set "UPDATE_DIR=%PICKED%"
) else (
    set "UPDATE_DIR=%PICKED%\%FOLDER_NAME%"
)
exit /b 0
