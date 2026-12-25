@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"
rem Independent playtest build. Saves go to D:\Lakeside-Playtest\UserData.
set "BASE=D:\Lakeside-Playtest\"
set "USERDIR=D:\Lakeside-Playtest\UserData"
if not exist "%USERDIR%" mkdir "%USERDIR%"
set "EXE="
if exist "%BASE%Windows\LakesideCottageUE.exe" set "EXE=%BASE%Windows\LakesideCottageUE.exe"
if not defined EXE if exist "%BASE%WindowsNoEditor\LakesideCottageUE.exe" set "EXE=%BASE%WindowsNoEditor\LakesideCottageUE.exe"
if not defined EXE if exist "%BASE%Windows\LakesideCottageUE-Win64-Shipping.exe" set "EXE=%BASE%Windows\LakesideCottageUE-Win64-Shipping.exe"
if not defined EXE if exist "%BASE%WindowsNoEditor\LakesideCottageUE-Win64-Shipping.exe" set "EXE=%BASE%WindowsNoEditor\LakesideCottageUE-Win64-Shipping.exe"
if not defined EXE goto missing
start "" "%EXE%" -UserDir="D:\Lakeside-Playtest\UserData" -windowed -ResX=1920 -ResY=1080
exit /b 0
:missing
echo 还没有找到打包好的试玩程序。
echo 请先运行这个打包脚本完成打包。
echo unreal-lakeside\Tools\build_playtest_pack.py
echo 打包完成以后再双击这个文件就能开始试玩。
pause
exit /b 1
