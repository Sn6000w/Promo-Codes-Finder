@echo off
chcp 65001 >nul
setlocal DisableDelayedExpansion
title Instalator Promo Codes Finder 2.9.0

set "APP_DIR=%LocalAppData%\Promo Codes Finder"
set "SRC_EXE=%~dp0build\Promo Codes Finder 2.9.0.exe"
set "SRC_AHK=%~dp0Promo Codes Finder 2.9.0.ahk"
set "FOLDER_NAME=Promo Codes Finder Updates"
set "UPDATE_DIR=%USERPROFILE%\Downloads\%FOLDER_NAME%"
set "REG_KEY=HKCU\Software\Promo_Codes_Finder"

for /f "tokens=2*" %%A in ('reg query "%REG_KEY%" /v "FolderAktualizacji" 2^>nul') do (
    if /I "%%A"=="REG_SZ" if not "%%B"=="" set "UPDATE_DIR=%%B"
)

echo ============================================================
echo   Instalator Promo Codes Finder 2.9.0
echo ============================================================
echo.

if not exist "%APP_DIR%" mkdir "%APP_DIR%"

echo Zamykanie ewentualnej dzialajacej instancji...
taskkill /FI "WINDOWTITLE eq Promo Codes Finder*" >nul 2>&1
timeout /t 1 /nobreak >nul

del /F /Q "%APP_DIR%\Promo Codes Finder *.ahk" >nul 2>&1
del /F /Q "%APP_DIR%\Promo Codes Finder *.exe" >nul 2>&1
del /F /Q "%APP_DIR%\Odinstaluj_Promo_Codes_Finder.bat" >nul 2>&1
del /F /Q "%APP_DIR%\Ustaw_Folder_Update.bat" >nul 2>&1
del /F /Q /A "%APP_DIR%\.pcf_core.ahk" >nul 2>&1
del /F /Q /A "%USERPROFILE%\Desktop\.pcf_core.ahk" >nul 2>&1
del /F /Q /A "%~dp0.pcf_core.ahk" >nul 2>&1

set "IS_EXE=0"
if exist "%SRC_EXE%" (
    echo Kopiowanie "Promo Codes Finder 2.9.0.exe" do %APP_DIR%...
    copy /Y "%SRC_EXE%" "%APP_DIR%\Promo Codes Finder 2.9.0.exe" >nul
    if errorlevel 1 (
        echo [BLAD] Nie udalo sie skopiowac "Promo Codes Finder 2.9.0.exe" ^(plik moze byc zablokowany^).
        pause
        exit /b 1
    )
    set "TARGET=%APP_DIR%\Promo Codes Finder 2.9.0.exe"
    set "IS_EXE=1"
) else if exist "%SRC_AHK%" (
    echo Kopiowanie pliku aplikacji do %APP_DIR%...
    copy /Y "%SRC_AHK%" "%APP_DIR%\Promo Codes Finder 2.9.0.ahk" >nul
    if errorlevel 1 (
        echo [BLAD] Nie udalo sie skopiowac pliku "Promo Codes Finder 2.9.0.ahk".
        pause
        exit /b 1
    )
    set "TARGET=%APP_DIR%\Promo Codes Finder 2.9.0.ahk"
) else (
    echo [BLAD] Nie znaleziono pliku aplikacji obok instalatora!
    pause
    exit /b 1
)

if exist "%~dp0promo_codes_finder.ico" copy /Y "%~dp0promo_codes_finder.ico" "%APP_DIR%\promo_codes_finder.ico" >nul 2>&1
if exist "%~dp0Panel_Admin_Promo_Codes_Finder.ahk" copy /Y "%~dp0Panel_Admin_Promo_Codes_Finder.ahk" "%APP_DIR%\Panel_Admin_Promo_Codes_Finder.ahk" >nul 2>&1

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

if "%IS_EXE%"=="0" if not defined AHK_RUN (
    echo.
    echo [INFO] Nie znaleziono AutoHotkey v2.0 na tym komputerze.
    echo Aby uruchomic aplikacje z pliku .ahk, zainstaluj bezplatny AutoHotkey v2.0:
    echo   https://www.autohotkey.com/
    echo Nastepnie uruchom ponownie Zainstaluj_Promo_Codes_Finder.bat
    echo albo najpierw zbuduj plik .exe uruchamiajac Zbuduj_EXE_i_Instalator.bat.
    echo.
    pause
    exit /b 1
)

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
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v "Promo_Codes_Finder" /f >nul 2>&1

echo Tworzenie skrotow na Pulpicie i w Menu Start...
set "SM_DIR=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Promo Codes Finder"
if not exist "%SM_DIR%" mkdir "%SM_DIR%" >nul 2>&1
if defined AHK_RUN goto :MakeLinksAhk
goto :MakeLinksPs

:MakeLinksAhk
set "SC_AHK=%TEMP%\pcf_make_links.ahk"
>"%SC_AHK%" echo #Requires AutoHotkey v2.0
>>"%SC_AHK%" echo d := EnvGet("APP_DIR")
>>"%SC_AHK%" echo t := EnvGet("TARGET")
>>"%SC_AHK%" echo isExe := (EnvGet("IS_EXE") = "1")
>>"%SC_AHK%" echo ico := FileExist(d "\promo_codes_finder.ico") ? (d "\promo_codes_finder.ico") : (isExe ? t : "")
>>"%SC_AHK%" echo sm := EnvGet("SM_DIR")
>>"%SC_AHK%" echo FileCreateShortcut(isExe ? t : A_AhkPath, A_Desktop "\Promo Codes Finder.lnk", d, isExe ? "" : ('"' t '"'), "Promo Codes Finder", ico)
>>"%SC_AHK%" echo FileCreateShortcut(isExe ? t : A_AhkPath, sm "\Promo Codes Finder.lnk", d, isExe ? "" : ('"' t '"'), "Promo Codes Finder", ico)
>>"%SC_AHK%" echo autoVal := 0
>>"%SC_AHK%" echo try autoVal := Integer(RegRead("HKCU\Software\Promo_Codes_Finder", "Autostart"))
>>"%SC_AHK%" echo st := A_Startup "\Promo_Codes_Finder.lnk"
>>"%SC_AHK%" echo if (autoVal = 1)
>>"%SC_AHK%" echo     FileCreateShortcut(isExe ? t : A_AhkPath, st, d, isExe ? "/tray" : ('"' t '" /tray'), "Promo Codes Finder", ico)
>>"%SC_AHK%" echo else if FileExist(st)
>>"%SC_AHK%" echo     FileDelete(st)
"%AHK_RUN%" "%SC_AHK%"
del /F /Q "%SC_AHK%" >nul 2>&1
goto :AfterLinks

:MakeLinksPs
powershell -NoProfile -Command "$ws = New-Object -ComObject WScript.Shell; $t = $env:TARGET; $d = $env:APP_DIR; $ico = $d + '\promo_codes_finder.ico'; $hasIco = Test-Path -LiteralPath $ico; $s1 = $ws.CreateShortcut([Environment]::GetFolderPath('Desktop') + '\Promo Codes Finder.lnk'); $s1.TargetPath = $t; $s1.WorkingDirectory = $d; $s1.IconLocation = $(if ($hasIco) { $ico } else { $t + ',0' }); $s1.Save(); $s2 = $ws.CreateShortcut($env:SM_DIR + '\Promo Codes Finder.lnk'); $s2.TargetPath = $t; $s2.WorkingDirectory = $d; $s2.IconLocation = $(if ($hasIco) { $ico } else { $t + ',0' }); $s2.Save()" >nul 2>&1

:AfterLinks

echo.
echo [OK] Promo Codes Finder 2.9.0 zostal zainstalowany w:
echo      %APP_DIR%
echo [OK] Folder aktualizacji:
echo      %UPDATE_DIR%
echo.
echo Uruchamianie aplikacji...
if "%IS_EXE%"=="1" (
    start "" "%TARGET%"
) else (
    start "" "%AHK_RUN%" "%TARGET%"
)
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
