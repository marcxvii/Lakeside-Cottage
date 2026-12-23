@echo off
setlocal
cd /d "%~dp0"
set "UE_EXE=D:\ue5.9\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe"
set "PROJ=%~dp0unreal-lakeside\LakesideCottageUE.uproject"
if not exist "%UE_EXE%" goto missing
if not exist "%PROJ%" goto missing
if not exist "%~dp0unreal-lakeside\Binaries\Win64\UnrealEditor-LakesideCottageUE.dll" goto missing
rem Output window 2560x1440. Internal render height is set by the project
rem AutoScreenPercentage curve (1440 display -> 1080 internal, TSR upscale),
rem not by this file. If the picture looks soft, check the machine-local
rem Saved\Config\WindowsEditor\GameUserSettings.ini window size first:
rem a stale ResolutionSize there overrides the -ResX/-ResY intent.
start "" "%UE_EXE%" "%PROJ%" -game -fullscreen -ResX=2560 -ResY=1440 -nosplash
exit /b 0
:missing
echo UE 5.9 or the compiled Lakeside Cottage project is missing.
pause
exit /b 1
