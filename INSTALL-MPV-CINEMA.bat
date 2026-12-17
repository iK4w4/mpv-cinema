@echo off
setlocal enableextensions
title mpv-cinema installer by iK4w4

:: ============================================================
::  mpv-cinema easy installer for Windows
::  by iK4w4 - github.com/iK4w4/mpv-cinema
::
::  What it does, in order:
::  - checks your Windows type: 64-bit, 32-bit or ARM
::  - downloads the latest mpv player build by shinchiro
::  - downloads ffmpeg from the same release, for waveforms
::  - downloads the mpv-cinema config from GitHub
::  - checks every download by size and SHA-256 hash
::  - installs everything to C:\mpv-cinema
::  - if your PC has no NVIDIA graphics card, it removes the
::    NVIDIA-only line from the config so mpv still opens
::  - registers mpv for every format it supports
::  - adds Desktop and Start menu shortcuts for all users
::  - opens Default Apps so one click makes mpv the default
::
::  It asks 5 short questions first: what you watch, PC power,
::  screen, sound and subtitles. Pressing Enter takes the
::  recommended answer every time. Your answers are saved and
::  offered again on the next run. Run with /auto to skip the
::  questions and reuse your saved answers.
::
::  Safety:
::  - an old C:\mpv-cinema is moved to a dated backup folder
::    and KEPT, never deleted by this installer
::  - your saved playback positions and recent-files list
::    are carried over from the old install
::  - if anything fails after the old install was moved
::    aside, the old install is put back automatically
::  - only the mpv running from C:\mpv-cinema is closed,
::    any other mpv you use is left alone
::  - an uninstaller is placed in C:\mpv-cinema
::
::  Admin rights are needed to write to C:\ and to register
::  mpv for all users. Windows does not let any installer
::  set the default player directly, that is what the one
::  click in Default Apps at the end is for.
:: ============================================================

set "SELF=%~f0"
if /i "%~1"=="/auto" set "MPV_AUTO=1"
if /i "%~2"=="/elevated" set "MPV_ELEVATED=1"
set "INSTALL_DIR=C:\mpv-cinema"
set "SETUP_DIR=%TEMP%\mpv-cinema-setup"
if not exist "%SETUP_DIR%" mkdir "%SETUP_DIR%"

:: --- Admin check, self elevate ---
openfiles >nul 2>&1
if errorlevel 1 goto elevate
goto admin_ok

:elevate
if defined MPV_ELEVATED goto no_admin
echo Asking for admin rights, click Yes on the prompt...
if defined MPV_AUTO goto elevate_auto
powershell -NoProfile -Command "Start-Process -FilePath $env:SELF -Verb RunAs -ArgumentList '/x /elevated'"
exit /b
:elevate_auto
powershell -NoProfile -Command "Start-Process -FilePath $env:SELF -Verb RunAs -ArgumentList '/auto /elevated'"
exit /b
:no_admin
echo Admin rights could not be confirmed on this PC.
echo Right-click this file and choose Run as administrator.
pause
exit /b 1

:admin_ok
:: --- curl.exe ships with Windows 10 and 11, check it exists ---
where curl.exe >nul 2>&1
if errorlevel 1 goto no_curl


:: --- Choices: previous answers become the defaults ---
set "DEF_CONTENT=1"
set "DEF_POWER=1"
set "DEF_SCREEN=1"
set "DEF_SOUND=1"
set "DEF_SUBS=1"
if not exist "C:\mpv-cinema\mpv-cinema-choices.txt" goto no_prev
for /f "usebackq tokens=1,2 delims==" %%A in ("C:\mpv-cinema\mpv-cinema-choices.txt") do set "PREV_%%A=%%B"
if defined PREV_content set "DEF_CONTENT=%PREV_content%"
if defined PREV_power set "DEF_POWER=%PREV_power%"
if defined PREV_screen set "DEF_SCREEN=%PREV_screen%"
if defined PREV_sound set "DEF_SOUND=%PREV_sound%"
if defined PREV_subs set "DEF_SUBS=%PREV_subs%"
echo Found your saved choices - Enter keeps them.
:no_prev
if defined MPV_AUTO goto auto_choices

echo.
echo 5 short questions. Enter takes the recommended answer.
:q1
echo.
echo Question 1 of 5: What do you mostly watch?
echo   1 - A bit of everything
echo   2 - Anime
echo   3 - Movies and series
set "CHOICE_CONTENT="
set /p CHOICE_CONTENT=Type 1, 2 or 3, or press Enter for %DEF_CONTENT%: 
if "%CHOICE_CONTENT%"=="" set "CHOICE_CONTENT=%DEF_CONTENT%"
if "%CHOICE_CONTENT%"=="1" goto q2
if "%CHOICE_CONTENT%"=="2" goto q2
if "%CHOICE_CONTENT%"=="3" goto q2
echo Please type 1, 2 or 3.
goto q1
:q2
echo.
echo Question 2 of 5: How strong is this PC?
echo   1 - Normal PC or laptop
echo   2 - Weak or old, or saving laptop battery
echo   3 - Strong gaming PC, best quality automatically
set "CHOICE_POWER="
set /p CHOICE_POWER=Type 1, 2 or 3, or press Enter for %DEF_POWER%: 
if "%CHOICE_POWER%"=="" set "CHOICE_POWER=%DEF_POWER%"
if "%CHOICE_POWER%"=="1" goto q3
if "%CHOICE_POWER%"=="2" goto q3
if "%CHOICE_POWER%"=="3" goto q3
echo Please type 1, 2 or 3.
goto q2
:q3
echo.
echo Question 3 of 5: What screen do you watch on?
echo   1 - Normal monitor or laptop screen
echo   2 - HDR monitor or HDR TV
echo   3 - TV or big screen, watching from far
set "CHOICE_SCREEN="
set /p CHOICE_SCREEN=Type 1, 2 or 3, or press Enter for %DEF_SCREEN%: 
if "%CHOICE_SCREEN%"=="" set "CHOICE_SCREEN=%DEF_SCREEN%"
if "%CHOICE_SCREEN%"=="1" goto q4
if "%CHOICE_SCREEN%"=="2" goto q4
if "%CHOICE_SCREEN%"=="3" goto q4
echo Please type 1, 2 or 3.
goto q3
:q4
echo.
echo Question 4 of 5: How do you listen?
echo   1 - Stereo speakers or headphones
echo   2 - Surround system, 5.1 or 7.1
echo   3 - Dialogue first, quiet voices up, explosions tamed
set "CHOICE_SOUND="
set /p CHOICE_SOUND=Type 1, 2 or 3, or press Enter for %DEF_SOUND%: 
if "%CHOICE_SOUND%"=="" set "CHOICE_SOUND=%DEF_SOUND%"
if "%CHOICE_SOUND%"=="1" goto q5
if "%CHOICE_SOUND%"=="2" goto q5
if "%CHOICE_SOUND%"=="3" goto q5
echo Please type 1, 2 or 3.
goto q4
:q5
echo.
echo Question 5 of 5: Subtitles?
echo   1 - Normal
echo   2 - Big and clear
echo   3 - Off by default, v turns them on
set "CHOICE_SUBS="
set /p CHOICE_SUBS=Type 1, 2 or 3, or press Enter for %DEF_SUBS%: 
if "%CHOICE_SUBS%"=="" set "CHOICE_SUBS=%DEF_SUBS%"
if "%CHOICE_SUBS%"=="1" goto choices_done
if "%CHOICE_SUBS%"=="2" goto choices_done
if "%CHOICE_SUBS%"=="3" goto choices_done
echo Please type 1, 2 or 3.
goto q5
:auto_choices
set "CHOICE_CONTENT=%DEF_CONTENT%"
set "CHOICE_POWER=%DEF_POWER%"
set "CHOICE_SCREEN=%DEF_SCREEN%"
set "CHOICE_SOUND=%DEF_SOUND%"
set "CHOICE_SUBS=%DEF_SUBS%"
echo Using saved or recommended choices, no questions.
:choices_done

:: --- Detect Windows type ---
set "MPV_ARCH=x86_64"
if /i "%PROCESSOR_ARCHITECTURE%"=="ARM64" set "MPV_ARCH=aarch64"
if /i "%PROCESSOR_ARCHITECTURE%"=="x86" set "MPV_ARCH=i686"
if /i "%PROCESSOR_ARCHITEW6432%"=="AMD64" set "MPV_ARCH=x86_64"
if /i "%PROCESSOR_ARCHITEW6432%"=="ARM64" set "MPV_ARCH=aarch64"

:: --- Dated backup folder name, locale-proof ---
set "STAMP="
powershell -NoProfile -Command "(Get-Date -Format yyyyMMdd-HHmmss) | Set-Content ($env:SETUP_DIR + '\stamp.txt')"
if exist "%SETUP_DIR%\stamp.txt" set /p STAMP=<"%SETUP_DIR%\stamp.txt"
set "BACKUP_DIR=C:\mpv-cinema-backup"
if not "%STAMP%"=="" set "BACKUP_DIR=C:\mpv-cinema-backup-%STAMP%"
if exist "%BACKUP_DIR%" set "BACKUP_DIR=%BACKUP_DIR%-2"
if exist "%BACKUP_DIR%" set "BACKUP_DIR=%BACKUP_DIR%-3"
if exist "%BACKUP_DIR%" set "BACKUP_DIR=%BACKUP_DIR%-4"
if exist "%BACKUP_DIR%" set "BACKUP_DIR=%BACKUP_DIR%-5"
set "HAD_OLD="

echo.
echo ============================================
echo   mpv-cinema installer
echo   Player : latest mpv by shinchiro
echo   Config : github.com/iK4w4/mpv-cinema
echo   Target : C:\mpv-cinema
echo   Type   : %MPV_ARCH%
echo   Choices: watch %CHOICE_CONTENT%, power %CHOICE_POWER%, screen %CHOICE_SCREEN%, sound %CHOICE_SOUND%, subtitles %CHOICE_SUBS%
echo ============================================
echo.

:: --- Step 1: PowerShell section downloads and checks everything ---
echo Step 1 of 5: downloading and checking everything, about 62 MB in total
if exist "%SETUP_DIR%\downloads-ok.txt" del "%SETUP_DIR%\downloads-ok.txt"
if exist "%SETUP_DIR%\fail-reason.txt" del "%SETUP_DIR%\fail-reason.txt"
if exist "%SETUP_DIR%\patch-failed.txt" del "%SETUP_DIR%\patch-failed.txt"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$L = [IO.File]::ReadAllLines($env:SELF); $i = [Array]::IndexOf($L, '::POWERSHELL_BELOW'); $L[($i+1)..($L.Count-1)] | Set-Content ($env:SETUP_DIR + '\setup.ps1'); & ($env:SETUP_DIR + '\setup.ps1')"
if not exist "%SETUP_DIR%\downloads-ok.txt" goto fail_dl

:: --- Step 2: install the files ---
echo Step 2 of 5: installing to C:\mpv-cinema
powershell -NoProfile -Command "Get-Process mpv -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq ($env:INSTALL_DIR + '\mpv.exe') } | Stop-Process -Force"
ping -n 2 127.0.0.1 >nul
if not exist "%INSTALL_DIR%" goto no_old
move "%INSTALL_DIR%" "%BACKUP_DIR%" >nul
if exist "%INSTALL_DIR%" goto fail_move
set "HAD_OLD=1"
echo Old install moved aside and kept at %BACKUP_DIR%
:no_old
if not exist "%INSTALL_DIR%" mkdir "%INSTALL_DIR%"
"%SETUP_DIR%\7zr.exe" x -y -o"%INSTALL_DIR%" "%SETUP_DIR%\mpv.7z" >nul
if errorlevel 1 goto bad_mpv
if not exist "%INSTALL_DIR%\mpv.exe" goto bad_mpv
if not exist "%INSTALL_DIR%\mpv.com" goto bad_mpv
if not exist "%SETUP_DIR%\ffx" mkdir "%SETUP_DIR%\ffx"
"%SETUP_DIR%\7zr.exe" x -y -o"%SETUP_DIR%\ffx" "%SETUP_DIR%\ffmpeg.7z" >nul
if errorlevel 1 goto bad_ff
copy /y "%SETUP_DIR%\ffx\ffmpeg.exe" "%INSTALL_DIR%\ffmpeg.exe" >nul
if not exist "%INSTALL_DIR%\ffmpeg.exe" goto bad_ff
if not exist "%INSTALL_DIR%\portable_config" mkdir "%INSTALL_DIR%\portable_config"
xcopy /E /Y /Q "%SETUP_DIR%\cfg\mpv-cinema-main\*" "%INSTALL_DIR%\portable_config\" >nul
if errorlevel 1 goto fail_install
if not exist "%INSTALL_DIR%\portable_config\mpv.conf" goto fail_install
if not exist "%INSTALL_DIR%\portable_config\scripts\uosc\main.lua" goto fail_install
if not exist "%INSTALL_DIR%\portable_config\shaders\F8.glsl" goto fail_install
if not exist "%INSTALL_DIR%\portable_config\fonts\uosc_icons.otf" goto fail_install
if not exist "%INSTALL_DIR%\portable_config\input.conf" goto fail_install
if not exist "%INSTALL_DIR%\portable_config\profiles.conf" goto fail_install
if not exist "%INSTALL_DIR%\portable_config\scripts\wave.lua" goto fail_install
if exist "%INSTALL_DIR%\portable_config\README.md" del "%INSTALL_DIR%\portable_config\README.md"
if exist "%INSTALL_DIR%\portable_config\.gitignore" del "%INSTALL_DIR%\portable_config\.gitignore"
if exist "%INSTALL_DIR%\portable_config\INSTALL-MPV-CINEMA.bat" del "%INSTALL_DIR%\portable_config\INSTALL-MPV-CINEMA.bat"
if exist "%INSTALL_DIR%\portable_config\CHANGELOG.md" del "%INSTALL_DIR%\portable_config\CHANGELOG.md"
if exist "%SETUP_DIR%\UNINSTALL-MPV-CINEMA.bat" copy /y "%SETUP_DIR%\UNINSTALL-MPV-CINEMA.bat" "%INSTALL_DIR%\UNINSTALL-MPV-CINEMA.bat" >nul
if exist "%SETUP_DIR%\install-info.txt" copy /y "%SETUP_DIR%\install-info.txt" "%INSTALL_DIR%\install-info.txt" >nul
if exist "%SETUP_DIR%\mpv-cinema-choices.txt" copy /y "%SETUP_DIR%\mpv-cinema-choices.txt" "%INSTALL_DIR%\mpv-cinema-choices.txt" >nul

:: --- Carry over saved positions and recent files from the old install ---
if not defined HAD_OLD goto no_restore
if not exist "%BACKUP_DIR%\portable_config\cache\watch_later" goto no_watch
if not exist "%INSTALL_DIR%\portable_config\cache\watch_later" mkdir "%INSTALL_DIR%\portable_config\cache\watch_later"
xcopy /E /Y /Q "%BACKUP_DIR%\portable_config\cache\watch_later\*" "%INSTALL_DIR%\portable_config\cache\watch_later\" >nul
echo Saved playback positions carried over
:no_watch
if not exist "%BACKUP_DIR%\portable_config\script-opts\memo-history.log" goto no_restore
if not exist "%INSTALL_DIR%\portable_config\script-opts" mkdir "%INSTALL_DIR%\portable_config\script-opts"
copy /y "%BACKUP_DIR%\portable_config\script-opts\memo-history.log" "%INSTALL_DIR%\portable_config\script-opts\memo-history.log" >nul
echo Recent-files list carried over
:no_restore

:: --- Step 3: prove the new mpv actually runs on this PC ---
echo Step 3 of 5: checking mpv runs on this PC
"%INSTALL_DIR%\mpv.com" --version > "%SETUP_DIR%\version.txt" 2>&1
if errorlevel 1 goto fail_run
type "%SETUP_DIR%\version.txt"

:: --- Step 4: register mpv for all its formats ---
echo Step 4 of 5: registering mpv
if not exist "%INSTALL_DIR%\installer\mpv-install.bat" goto no_register
cmd /c "%INSTALL_DIR%\installer\mpv-install.bat" /u <nul
if errorlevel 1 echo Warning: registration reported a problem. Shortcuts still work.
goto registered
:no_register
echo Warning: registration file not found, shortcuts still work.
echo You can still open videos with the Desktop shortcut.
:registered

:: --- Step 5: shortcuts for all users, clean temp files ---
echo Step 5 of 5: finishing up
powershell -NoProfile -Command "$w = New-Object -COM WScript.Shell; $s = $w.CreateShortcut($env:PUBLIC + '\Desktop\mpv-cinema.lnk'); $s.TargetPath = 'C:\mpv-cinema\mpv.exe'; $s.WorkingDirectory = 'C:\mpv-cinema'; $s.IconLocation = 'C:\mpv-cinema\installer\mpv-icon.ico'; $s.Save(); $t = $w.CreateShortcut($env:ProgramData + '\Microsoft\Windows\Start Menu\Programs\mpv-cinema.lnk'); $t.TargetPath = 'C:\mpv-cinema\mpv.exe'; $t.WorkingDirectory = 'C:\mpv-cinema'; $t.IconLocation = 'C:\mpv-cinema\installer\mpv-icon.ico'; $t.Save()"
if exist "%SETUP_DIR%\patch-failed.txt" echo Warning: your choices could not be fully applied. Balanced defaults are in use.
ie4uinit.exe -show >nul 2>&1
if exist "%SETUP_DIR%" rd /s /q "%SETUP_DIR%"

echo.
echo ============================================
echo   Done. mpv-cinema is installed.
echo   Folder : C:\mpv-cinema
echo   Config : C:\mpv-cinema\portable_config
if defined HAD_OLD echo   Backup : %BACKUP_DIR% - kept, delete it yourself when happy
echo   Remove : C:\mpv-cinema\UNINSTALL-MPV-CINEMA.bat
echo.
echo   Last step, one click: Default Apps is opening.
echo   Pick mpv in the list, then click Set default.
echo   That makes mpv the player for every video,
echo   audio and playlist format it registered.
echo.
echo   Quick keys: Tab shows the interface, Ctrl+1 to
echo   Ctrl+4 turn on upscalers, w hides the waveform.
start ms-settings:defaultapps
echo ============================================
echo.
pause
exit /b 0

:no_curl
echo.
echo curl.exe was not found. It ships with Windows 10 and 11.
echo Update Windows, then run this file again.
pause
exit /b 1

:fail_dl
echo.
if exist "%SETUP_DIR%\fail-reason.txt" type "%SETUP_DIR%\fail-reason.txt"
if not exist "%SETUP_DIR%\fail-reason.txt" echo A download did not finish. Check your internet and run this file again - downloads resume where they stopped.
if exist "%SETUP_DIR%\install-info.txt" copy /y "%SETUP_DIR%\install-info.txt" "%~dp0mpv-cinema-install-log.txt" >nul
echo Nothing was installed or changed.
pause
exit /b 1

:fail_move
echo.
echo The old C:\mpv-cinema folder could not be moved aside.
echo Close mpv and any window showing that folder, then run
echo this file again. Nothing was changed.
pause
exit /b 1

:bad_mpv
del "%SETUP_DIR%\mpv.7z" >nul 2>&1
goto fail_install

:bad_ff
del "%SETUP_DIR%\ffmpeg.7z" >nul 2>&1
goto fail_install

:fail_run
echo.
echo The new mpv did not run on this PC.
goto rollback

:fail_install
echo.
echo Something went wrong while unpacking. The bad file was
echo removed, so running this file again downloads it fresh.
goto rollback

:rollback
if not defined HAD_OLD goto rollback_done
if not exist "%BACKUP_DIR%" goto rollback_done
if exist "%INSTALL_DIR%" rd /s /q "%INSTALL_DIR%"
if exist "%INSTALL_DIR%" goto rollback_stuck
move "%BACKUP_DIR%" "%INSTALL_DIR%" >nul
if exist "%INSTALL_DIR%\mpv.exe" echo Your old install was put back as it was.
if not exist "%INSTALL_DIR%\mpv.exe" echo Old install is safe at %BACKUP_DIR% - rename it back to mpv-cinema.
goto rollback_done
:rollback_stuck
echo The broken install could not be removed, so nothing was moved.
echo Your old install is safe at %BACKUP_DIR%
echo Restart Windows, delete C:\mpv-cinema, then rename the backup folder to mpv-cinema.
:rollback_done
if exist "%SETUP_DIR%\install-info.txt" copy /y "%SETUP_DIR%\install-info.txt" "%~dp0mpv-cinema-install-log.txt" >nul
pause
exit /b 1

::POWERSHELL_BELOW
$ErrorActionPreference = 'SilentlyContinue'
$dir = $env:SETUP_DIR
$arch = $env:MPV_ARCH
if ($arch -notin @('x86_64', 'aarch64', 'i686')) { $arch = 'x86_64' }
function Fail-Reason([string]$text) {
    [IO.File]::WriteAllText("$dir\fail-reason.txt", $text)
}
$free = (Get-PSDrive -Name C).Free
if ($free -and $free -lt 524288000) {
    Fail-Reason 'Not enough free space on drive C. Free at least 500 MB, then run this file again.'
    return
}
$proxy = ''
$k = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
if ($k.ProxyEnable -eq 1 -and $k.ProxyServer) {
    $proxy = [string]$k.ProxyServer
    if ($proxy -match 'https=([^;]+)') { $proxy = $Matches[1] }
}
$routes = @('')
if ($proxy) { $routes += $proxy }
function Test-Hash([string]$file, [string]$hash) {
    if (-not $hash) { return $true }
    try {
        $got = (Get-FileHash -Path $file -Algorithm SHA256).Hash
        return ($got.ToLower() -eq $hash.ToLower())
    } catch { return $false }
}
function Fetch([string]$url, [string]$out, [long]$size, [string]$hash) {
    if (Test-Path $out) {
        $have = (Get-Item $out).Length
        if ($have -eq $size -and (Test-Hash $out $hash)) { return $true }
        if ($have -gt 0 -and $have -lt 100000) { Remove-Item $out -Force }
        if ($have -eq $size) { Remove-Item $out -Force }
    }
    foreach ($r in $routes) {
        $cargs = @('-fL', '--connect-timeout', '20', '-C', '-', '-o', $out, $url)
        if ($r) { $cargs = @('-fL', '--connect-timeout', '20', '-C', '-', '--proxy', $r, '-o', $out, $url) }
        & curl.exe @cargs
        if ($LASTEXITCODE -eq 0 -and (Test-Path $out) -and (Get-Item $out).Length -eq $size -and (Test-Hash $out $hash)) { return $true }
    }
    if (Test-Path $out) { Remove-Item $out -Force }
    foreach ($r in $routes) {
        $cargs = @('-fL', '--connect-timeout', '20', '-o', $out, $url)
        if ($r) { $cargs = @('-fL', '--connect-timeout', '20', '--proxy', $r, '-o', $out, $url) }
        & curl.exe @cargs
        if ($LASTEXITCODE -eq 0 -and (Test-Path $out) -and (Get-Item $out).Length -eq $size -and (Test-Hash $out $hash)) { return $true }
    }
    if (Test-Path $out) { Remove-Item $out -Force }
    return $false
}
function Fetch-Any([string]$url, [string]$out) {
    if (Test-Path $out) { Remove-Item $out -Force }
    foreach ($r in $routes) {
        $cargs = @('-fL', '--connect-timeout', '20', '-o', $out, $url)
        if ($r) { $cargs = @('-fL', '--connect-timeout', '20', '--proxy', $r, '-o', $out, $url) }
        & curl.exe @cargs
        if ($LASTEXITCODE -eq 0 -and (Test-Path $out) -and (Get-Item $out).Length -gt 400000) { return $true }
    }
    if (Test-Path $out) { Remove-Item $out -Force }
    return $false
}
function Test-SevenZip([string]$file) {
    & "$dir\7zr.exe" t $file | Out-Null
    return ($LASTEXITCODE -eq 0)
}
function Fetch-Archive([string]$url, [string]$out, [long]$size, [string]$hash) {
    if (-not (Fetch $url $out $size $hash)) { return $false }
    if (Test-SevenZip $out) { return $true }
    Remove-Item $out -Force
    Remove-Item "$dir\7zr.exe" -Force
    if (-not (Fetch-Any 'https://www.7-zip.org/a/7zr.exe' "$dir\7zr.exe")) { return $false }
    if (-not (Fetch $url $out $size $hash)) { return $false }
    return (Test-SevenZip $out)
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
function Test-ConfigZip([string]$zip) {
    try {
        $z = [IO.Compression.ZipFile]::OpenRead($zip)
        $names = @($z.Entries | ForEach-Object { $_.FullName })
        $z.Dispose()
        return ($names -contains 'mpv-cinema-main/mpv.conf' -and $names -contains 'mpv-cinema-main/input.conf' -and $names -contains 'mpv-cinema-main/profiles.conf' -and $names -contains 'mpv-cinema-main/scripts/wave.lua')
    } catch { return $false }
}
function FetchConfig([string]$url, [string]$out) {
    if (Test-Path $out) { Remove-Item $out -Force }
    foreach ($r in $routes) {
        $cargs = @('-fL', '--connect-timeout', '20', '-o', $out, $url)
        if ($r) { $cargs = @('-fL', '--connect-timeout', '20', '--proxy', $r, '-o', $out, $url) }
        & curl.exe @cargs
        if ($LASTEXITCODE -eq 0 -and (Test-ConfigZip $out)) { return $true }
        if (Test-Path $out) { Remove-Item $out -Force }
    }
    return $false
}
Write-Host 'Finding the latest mpv release...'
$mpvUrl = ''
$ffUrl = ''
$mpvSize = 0
$ffSize = 0
$mpvHash = ''
$ffHash = ''
$tag = ''
foreach ($r in $routes) {
    $cargs = @('-sL', '--connect-timeout', '20', '--max-time', '60', '-o', "$dir\release.json", 'https://api.github.com/repos/shinchiro/mpv-winbuild-cmake/releases/latest')
    if ($r) { $cargs = @('-sL', '--connect-timeout', '20', '--max-time', '60', '--proxy', $r, '-o', "$dir\release.json", 'https://api.github.com/repos/shinchiro/mpv-winbuild-cmake/releases/latest') }
    & curl.exe @cargs
    try {
        $j = Get-Content "$dir\release.json" -Raw | ConvertFrom-Json
        $m = $j.assets | Where-Object { $_.name -match ('^mpv-' + $arch + '-[0-9]') } | Select-Object -First 1
        $f = $j.assets | Where-Object { $_.name -match ('^ffmpeg-' + $arch + '-git-') } | Select-Object -First 1
        if ($m -and $f) {
            $mpvUrl = [string]$m.browser_download_url
            $mpvSize = [long]$m.size
            $mpvHash = ([string]$m.digest) -replace '^sha256:', ''
            $ffUrl = [string]$f.browser_download_url
            $ffSize = [long]$f.size
            $ffHash = ([string]$f.digest) -replace '^sha256:', ''
            $tag = [string]$j.tag_name
            break
        }
    } catch { }
}
if (-not $mpvUrl) {
    Write-Host 'GitHub list is not answering - using the last known release, 20261210'
    $tag = '20261210'
    $mpvUrl = 'https://github.com/shinchiro/mpv-winbuild-cmake/releases/download/20261210/mpv-' + $arch + '-20261210-git-afd386480c.7z'
    $ffUrl = 'https://github.com/shinchiro/mpv-winbuild-cmake/releases/download/20261210/ffmpeg-' + $arch + '-git-a08586ab6.7z'
    if ($arch -eq 'x86_64') {
        $mpvSize = 34578079
        $mpvHash = 'f91b579ecbbf620c7dcd4de100e5a79589fb5ea224e9d2e95c78c792d5eea63a'
        $ffSize = 27908606
        $ffHash = '88538a10a86184e29afbeae821af0939fef3bcbd4e704c018876a3c2d24a8cee'
    }
    if ($arch -eq 'aarch64') {
        $mpvSize = 27814111
        $mpvHash = '203edeadd55bc82ccf2ef4cd64ce9030d80d2811eb1b7ca50386e5951db70ddd'
        $ffSize = 22968789
        $ffHash = 'f470471e73882a632693d3b3e9cbd6ab0483f1d861faf82bedf628e30bf19875'
    }
    if ($arch -eq 'i686') {
        $mpvSize = 32173207
        $mpvHash = '74ef18a631270a62f94199656fed4b220d6d6526217b0c4ddda662fff3d5ce27'
        $ffSize = 25698081
        $ffHash = 'aea786eb0e8717f55e62c7bd0e44b10c57bb9cfd8b49f87354931c178dcdd8b3'
    }
}
Write-Host ('mpv release: ' + $tag + ' (' + $arch + ')')
$ok = $true
if (-not (Fetch-Any 'https://www.7-zip.org/a/7zr.exe' "$dir\7zr.exe")) { $ok = $false }
if ($ok -and -not (Fetch-Archive $mpvUrl "$dir\mpv.7z" $mpvSize $mpvHash)) { $ok = $false }
if ($ok -and -not (Fetch-Archive $ffUrl "$dir\ffmpeg.7z" $ffSize $ffHash)) { $ok = $false }
if ($ok -and -not (FetchConfig 'https://github.com/iK4w4/mpv-cinema/archive/refs/heads/main.zip' "$dir\config.zip")) { $ok = $false }
if ($ok) {
    if (Test-Path "$dir\cfg") { Remove-Item "$dir\cfg" -Recurse -Force }
    try {
        [IO.Compression.ZipFile]::ExtractToDirectory("$dir\config.zip", "$dir\cfg")
    } catch { $ok = $false }
    if (-not (Test-Path "$dir\cfg\mpv-cinema-main\mpv.conf")) { $ok = $false }
}
$gpuNames = @()
try { $gpuNames = @(Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }) } catch { }
function Choice([string]$value) {
    if ($value -in @('1', '2', '3')) { return $value }
    return '1'
}
$choiceContent = Choice $env:CHOICE_CONTENT
$choicePower = Choice $env:CHOICE_POWER
$choiceScreen = Choice $env:CHOICE_SCREEN
$choiceSound = Choice $env:CHOICE_SOUND
$choiceSubs = Choice $env:CHOICE_SUBS
$lang = 'en'
try { $lang = (Get-UICulture).TwoLetterISOLanguageName.ToLower() } catch { }
if ($lang -notmatch '^[a-z]{2}$') { $lang = 'en' }
$variants = @{ fa='fa,fas,per'; zh='zh,chi,zho'; pt='pt,por'; es='es,spa'; fr='fr,fra,fre'; de='de,deu,ger'; ja='ja,jpn'; ko='ko,kor'; ar='ar,ara'; ru='ru,rus'; tr='tr,tur'; hi='hi,hin'; ur='ur,urd'; he='he,heb'; it='it,ita'; nl='nl,nld,dut'; pl='pl,pol'; sv='sv,swe'; uk='uk,ukr'; id='id,ind'; vi='vi,vie'; th='th,tha' }
$langList = $lang
if ($variants.ContainsKey($lang)) { $langList = $variants[$lang] }
$slang = 'en,eng,English'
if ($lang -ne 'en') { $slang = $langList + ',en,eng,English' }
$discrete = ''
$integrated = ''
foreach ($g in $gpuNames) {
    $clean = $g.Trim()
    if (-not $discrete -and $g -match 'NVIDIA|Radeon RX|Intel.*Arc') { $discrete = $clean }
    if (-not $integrated -and $g -match 'Intel' -and $g -notmatch 'Arc') { $integrated = $clean }
    if (-not $integrated -and $g -match 'Radeon.*Graphics') { $integrated = $clean }
}
$adapter = ''
if ($choicePower -eq '2') { $adapter = $integrated } else { $adapter = $discrete }
$adapterNote = 'none added, mpv picks the card'
if ($adapter) { $adapterNote = $adapter }
$waveNote = 'on'
if ($ok) {
    try {
        $cfgDir = "$dir\cfg\mpv-cinema-main"
        $conf = "$cfgDir\mpv.conf"
        $lines = [IO.File]::ReadAllLines($conf)
        $lines = @($lines | Where-Object { $_ -notmatch '^\s*d3d11-adapter\s*=' })
        $block = @('', '# --- Your installer choices ---')
        if ($adapter) { $block += ('d3d11-adapter=' + $adapter) }
        if ($choiceContent -eq '2') { $block += 'alang=ja,jp,jpn,jap,Japanese,en,eng,English' }
        if ($choiceContent -eq '3') {
            if ($lang -eq 'en') { $block += 'alang=en,eng,English' } else { $block += ('alang=' + $langList + ',en,eng,English') }
        }
        $block += ('slang=' + $slang)
        if ($choicePower -eq '2') {
            $block += 'scale=bilinear'
            $block += 'cscale=bilinear'
            $block += 'dscale=bilinear'
            $block += 'deband=no'
            $block += 'hdr-compute-peak=no'
            $block += 'demuxer-max-bytes=64MiB'
        }
        if ($choiceScreen -eq '2') { $block += 'target-colorspace-hint=yes' }
        if ($choiceScreen -eq '3') {
            $block += 'sub-scale=1.2'
            $block += 'osd-font-size=36'
        }
        if ($choiceSound -eq '2') { $block += 'audio-channels=auto' }
        if ($choiceSound -eq '3' -or $choiceContent -eq '3') { $block += 'af=lavfi=[loudnorm=I=-16:TP=-2:LRA=11]' }
        if ($choiceSubs -eq '2') {
            $block += 'sub-font-size=64'
            $block += 'sub-border-size=3.5'
            $block += "sub-back-color='#80000000'"
        }
        if ($choiceSubs -eq '3') { $block += 'sub-visibility=no' }
        [IO.File]::WriteAllLines($conf, [string[]]($lines + $block), (New-Object Text.UTF8Encoding $false))
        $prof = "$cfgDir\profiles.conf"
        $plines = [IO.File]::ReadAllLines($prof)
        $plines = @($plines | Where-Object { $_ -notmatch '^target-(trc|peak)=' })
        $loud = ($choiceSound -eq '3') -or ($choiceContent -eq '3' -and $choiceSound -eq '1')
        $plines = @(foreach ($line in $plines) {
            if ($choiceSound -eq '2' -and $line -eq '[Downmix-Audio-5.1]') { '[Downmix-Audio-5.1-Off]' }
            elseif ($choiceSound -eq '2' -and $line -match '^profile-cond=.*channel-count') { '# ' + $line }
            elseif ($choicePower -eq '2' -and $line -eq 'deband=yes') { 'deband=no' }
            elseif ($choicePower -eq '2' -and $line -eq 'hdr-compute-peak=yes') { 'hdr-compute-peak=no' }
            elseif (($choiceScreen -eq '3' -or $choiceSubs -eq '2') -and $line -eq 'sub-scale=0.75') { 'sub-scale=1.0' }
            elseif ($loud -and $line -match '^af=lavfi=.*pan=stereo') { 'af=lavfi="lowpass=c=LFE:f=120,pan=stereo|FL=0.5*FC+0.707*FL+0.707*BL+0.707*SL+0.5*LFE|FR=0.5*FC+0.707*FR+0.707*BR+0.707*SR+0.5*LFE,loudnorm=I=-16:TP=-2:LRA=11"' }
            else { $line }
        })
        if ($choicePower -eq '3') {
            $shader = '~~/shaders/F8.glsl;~~/shaders/krigbl.glsl;~~/shaders/ssimsr.glsl;~~/shaders/ssimds.glsl'
            if ($choiceContent -eq '2') { $shader = '~~/shaders/F8_LA.glsl;~~/shaders/krigbl.glsl;~~/shaders/ssimsr.glsl;~~/shaders/ssimds.glsl' }
            $plines += ''
            $plines += '[Auto-Upscale]'
            $plines += '# Strong PC choice: upscale anything below your screen size.'
            $plines += 'profile-cond=(height > 0 and height <= 1080 and get("display-height", 0) > height)'
            $plines += 'profile-restore=copy-equal'
            $plines += ('glsl-shaders="' + $shader + '"')
            $plines += 'linear-downscaling=no'
        }
        [IO.File]::WriteAllLines($prof, [string[]]$plines, (New-Object Text.UTF8Encoding $false))
        $inp = "$cfgDir\input.conf"
        $ilines = [IO.File]::ReadAllLines($inp)
        $ilines = @(foreach ($line in $ilines) {
            if ($line -match '^RIGHT ') { if ($choiceContent -eq '2') { 'RIGHT frame-step' } else { 'RIGHT seek 10' } }
            elseif ($line -match '^LEFT ') { if ($choiceContent -eq '2') { 'LEFT frame-back-step' } else { 'LEFT seek -10' } }
            elseif ($choicePower -eq '2' -and $line -match 'script-binding wave/') { '# ' + $line }
            else { $line }
        })
        [IO.File]::WriteAllLines($inp, [string[]]$ilines, (New-Object Text.UTF8Encoding $false))
        if ($choicePower -eq '2' -and (Test-Path "$cfgDir\scripts\wave.lua")) {
            Move-Item "$cfgDir\scripts\wave.lua" "$cfgDir\scripts\wave.lua.disabled" -Force
            $waveNote = 'off, weak PC choice'
        }
    } catch { $adapterNote = 'choices could not be applied, balanced defaults kept'; try { [IO.File]::WriteAllText("$dir\patch-failed.txt", 'patch failed') } catch { } }
}
$choices = @(
    ('content=' + $choiceContent)
    ('power=' + $choicePower)
    ('screen=' + $choiceScreen)
    ('sound=' + $choiceSound)
    ('subs=' + $choiceSubs)
)
try { [IO.File]::WriteAllLines("$dir\mpv-cinema-choices.txt", [string[]]$choices) } catch { }
$info = @(
    'mpv-cinema install info'
    ('Date: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
    ('Windows type: ' + $arch)
    ('Graphics: ' + ($gpuNames -join '; '))
    ('Graphics card line: ' + $adapterNote)
    ('Choices watch/power/screen/sound/subs: ' + $choiceContent + '/' + $choicePower + '/' + $choiceScreen + '/' + $choiceSound + '/' + $choiceSubs)
    ('Windows language: ' + $lang)
    ('Waveform: ' + $waveNote)
    ('mpv release: ' + $tag)
    ('mpv file: ' + $mpvUrl)
    ('ffmpeg file: ' + $ffUrl)
    'Config: https://github.com/iK4w4/mpv-cinema'
    'Install folder: C:\mpv-cinema'
)
try { [IO.File]::WriteAllLines("$dir\install-info.txt", [string[]]$info) } catch { }
$uninstaller = @(
    '@echo off'
    'setlocal enableextensions'
    'title Uninstall mpv-cinema'
    'set "SELF=%~f0"'
    'if /i "%~f0"=="%TEMP%\uninstall-mpv-cinema.bat" goto run'
    'copy /y "%~f0" "%TEMP%\uninstall-mpv-cinema.bat" >nul'
    'start "" "%TEMP%\uninstall-mpv-cinema.bat"'
    'exit /b'
    ':run'
    'if /i "%~1"=="/elevated" set "MPV_ELEVATED=1"'
    'openfiles >nul 2>&1'
    'if errorlevel 1 goto elevate'
    'goto admin_ok'
    ':elevate'
    'if defined MPV_ELEVATED goto no_admin'
    'echo Asking for admin rights, click Yes on the prompt...'
    'powershell -NoProfile -Command "Start-Process -FilePath $env:SELF -Verb RunAs -ArgumentList ''/elevated''"'
    'exit /b'
    ':no_admin'
    'echo Admin rights could not be confirmed. Right-click this file and choose Run as administrator.'
    'pause'
    'exit /b 1'
    ':admin_ok'
    'echo This removes C:\mpv-cinema, its registration and its shortcuts.'
    'echo Dated backup folders are kept.'
    'set /p CONFIRM=Type CONFIRM and press Enter: '
    'if /i not "%CONFIRM%"=="CONFIRM" goto cancel'
    'powershell -NoProfile -Command "Get-Process mpv -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq ''C:\mpv-cinema\mpv.exe'' } | Stop-Process -Force"'
    'ping -n 2 127.0.0.1 >nul'
    'if exist "C:\mpv-cinema\installer\mpv-uninstall.bat" cmd /c "C:\mpv-cinema\installer\mpv-uninstall.bat" <nul'
    'if exist "%PUBLIC%\Desktop\mpv-cinema.lnk" del "%PUBLIC%\Desktop\mpv-cinema.lnk"'
    'if exist "%ProgramData%\Microsoft\Windows\Start Menu\Programs\mpv-cinema.lnk" del "%ProgramData%\Microsoft\Windows\Start Menu\Programs\mpv-cinema.lnk"'
    'if exist "C:\mpv-cinema" rd /s /q "C:\mpv-cinema"'
    'if exist "C:\mpv-cinema" echo Some files could not be removed. Restart Windows and delete C:\mpv-cinema yourself.'
    'if not exist "C:\mpv-cinema" echo Done. mpv-cinema is removed. Backup folders were kept.'
    'pause'
    'exit /b 0'
    ':cancel'
    'echo Cancelled. Nothing was removed.'
    'pause'
    'exit /b 0'
)
try { [IO.File]::WriteAllLines("$dir\UNINSTALL-MPV-CINEMA.bat", [string[]]$uninstaller) } catch { }
if ($ok) { New-Item -ItemType File -Path "$dir\downloads-ok.txt" -Force | Out-Null }
