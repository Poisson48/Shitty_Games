@echo off
setlocal
rem ADB sans fil ? connexion rapide au telephone (Wi-Fi).
rem Usage :
rem   tools\adb_wifi.bat                  -> connecte 192.168.1.87:5555 et liste
rem   tools\adb_wifi.bat 192.168.1.50     -> connecte une autre IP
rem   tools\adb_wifi.bat install          -> installe build\android\shitty_games.apk
rem   tools\adb_wifi.bat shell getprop ro.product.model
set IP=%~1
if "%IP%"=="" set IP=192.168.1.87
set SERIAL=%IP%:5555
adb start-server >nul 2>&1
adb connect %SERIAL%
adb devices -l
if /I "%~2"=="install" adb -s %SERIAL% install -r "%~dp0..\build\android\shitty_games.apk"
if /I "%~2"=="shell" adb -s %SERIAL% shell %3 %4 %5 %6
endlocal
