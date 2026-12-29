@echo off
chcp 65001 >nul
setlocal DisableDelayedExpansion
title Odinstalowywanie Promo Codes Finder 2.2.5

echo Zamykanie Promo Codes Finder...
taskkill /F /FI "WINDOWTITLE eq Promo Codes Finder*" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object { (($_.Name -match '^(Promo Codes Finder|AutoHotkey).*\.exe$' -and $_.CommandLine -match 'Promo Codes Finder|\.pcf_core\.ahk') -or ($_.CommandLine -match 'PCF_(?:Verify|Harvest)_')) -and $_.ProcessId -ne $PID } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }" >nul 2>&1

echo Usuwanie skrotow, plikow tymczasowych i wpisu autostartu...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$desk = [Environment]::GetFolderPath('Desktop') + '\Promo Codes Finder.lnk'; if (Test-Path -LiteralPath $desk) { Remove-Item -LiteralPath $desk -Force -ErrorAction SilentlyContinue }; " ^
    "$dCore = [Environment]::GetFolderPath('Desktop') + '\.pcf_core.ahk'; if (Test-Path -LiteralPath $dCore) { attrib -h -s $dCore 2>$null; Remove-Item -LiteralPath $dCore -Force -ErrorAction SilentlyContinue }; " ^
    "$sm = [Environment]::GetFolderPath('Programs') + '\Promo Codes Finder'; if (Test-Path -LiteralPath $sm) { Remove-Item -LiteralPath $sm -Recurse -Force -ErrorAction SilentlyContinue }; " ^
    "$st = [Environment]::GetFolderPath('Startup') + '\Promo_Codes_Finder.lnk'; if (Test-Path -LiteralPath $st) { Remove-Item -LiteralPath $st -Force -ErrorAction SilentlyContinue }; " ^
    "Get-ChildItem -LiteralPath $env:TEMP -Directory -Filter 'Promo_Codes_Finder_Update_*' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue; " ^
    "Get-ChildItem -LiteralPath $env:TEMP -Directory -Filter 'PCF_*' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue" >nul 2>&1
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v "Promo_Codes_Finder" /f >nul 2>&1

echo Usuwanie ustawien z rejestru...
reg delete "HKCU\Software\Promo_Codes_Finder" /f >nul 2>&1

echo Usuwanie plikow aplikacji...
set "APP_DIR=%LocalAppData%\Promo Codes Finder"
set "SELF_DIR=%~dp0"
if "%SELF_DIR:~-1%"=="\" set "SELF_DIR=%SELF_DIR:~0,-1%"

if /I "%SELF_DIR%"=="%APP_DIR%" (
    echo.
    echo [OK] Promo Codes Finder zostal odinstalowany. Folder aplikacji zostanie usuniety po zamknieciu okna.
    pause
    start "" /min /D "%TEMP%" cmd /c "timeout /t 2 /nobreak >nul & rmdir /S /Q "%APP_DIR%" >nul 2>&1"
    exit /b 0
) else (
    if exist "%APP_DIR%" rmdir /S /Q "%APP_DIR%" >nul 2>&1
)

echo.
echo [OK] Promo Codes Finder zostal calkowicie odinstalowany.
pause
