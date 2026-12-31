@echo off
chcp 65001 >nul
setlocal DisableDelayedExpansion
title Odinstalowywanie Promo Codes Finder 3.0.0

echo Zamykanie Promo Codes Finder...
taskkill /FI "WINDOWTITLE eq Promo Codes Finder*" >nul 2>&1
timeout /t 1 /nobreak >nul

echo Usuwanie skrotow, plikow tymczasowych i wpisu autostartu...
del /F /Q "%USERPROFILE%\Desktop\Promo Codes Finder.lnk" >nul 2>&1
del /F /Q /A "%USERPROFILE%\Desktop\.pcf_core.ahk" >nul 2>&1
del /F /Q "%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\Promo_Codes_Finder.lnk" >nul 2>&1
if exist "%APPDATA%\Microsoft\Windows\Start Menu\Programs\Promo Codes Finder" rmdir /S /Q "%APPDATA%\Microsoft\Windows\Start Menu\Programs\Promo Codes Finder" >nul 2>&1
for /D %%D in ("%TEMP%\Promo_Codes_Finder_Update_*") do rmdir /S /Q "%%D" >nul 2>&1
for /D %%D in ("%TEMP%\PCF_*") do rmdir /S /Q "%%D" >nul 2>&1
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
    start "" /min /D "%TEMP%" cmd /c "ping -n 3 127.0.0.1 >nul & rmdir /S /Q "%APP_DIR%" >nul 2>&1"
    exit /b 0
) else (
    if exist "%APP_DIR%" rmdir /S /Q "%APP_DIR%" >nul 2>&1
if exist "%LocalAppData%\Programs\Promo Codes Finder" rmdir /S /Q "%LocalAppData%\Programs\Promo Codes Finder" >nul 2>&1
)

echo.
echo [OK] Promo Codes Finder zostal calkowicie odinstalowany.
pause
