@echo off
setlocal
cd /d "%~dp0"
set "UE_EXE=D:\ue5.9\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe"
set "PROJ=%~dp0unreal-lakeside\LakesideCottageUE.uproject"
if not exist "%UE_EXE%" goto missing
if not exist "%PROJ%" goto missing
if not exist "%~dp0unreal-lakeside\Binaries\Win64\UnrealEditor-LakesideCottageUE.dll" goto missing
rem Physical pixels. F6 small window, F7 QHD, F8 borderless on current monitor.
start "" "%UE_EXE%" "%PROJ%" -game -windowed -ResX=1600 -ResY=900 -nosplash
exit /b 0
:missing
echo UE 5.9 or the compiled Lakeside Cottage project is missing.
pause
exit /b 1
