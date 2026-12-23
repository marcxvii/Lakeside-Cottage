@echo off
setlocal
cd /d "%~dp0"
set "UE_EXE=D:\ue5.9\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe"
set "PROJ=%~dp0unreal-lakeside\LakesideCottageUE.uproject"
if not exist "%UE_EXE%" goto missing
if not exist "%PROJ%" goto missing
if not exist "%~dp0unreal-lakeside\Binaries\Win64\UnrealEditor-LakesideCottageUE.dll" goto missing
rem Windowed 1600x900 by default (producer request 2026-12-23): drag the
rem window corners to resize while playing; Alt+Enter toggles fullscreen.
rem Internal render height follows the window height via the project
rem AutoScreenPercentage curve in DefaultEngine.ini (1440 display -> 1080
rem internal; 900 display -> about 800 internal), so enlarging the window
rem also raises render resolution automatically. If the entry still opens
rem fullscreen or at the wrong size, the machine-local
rem Saved\Config\WindowsEditor\GameUserSettings.ini (FullscreenMode /
rem ResolutionSize) is stale -- delete that file and relaunch.
rem NOTE: this file must keep CRLF line endings; cmd.exe mangles LF-only
rem batch files (enforced by .gitattributes eol=crlf for *.cmd).
start "" "%UE_EXE%" "%PROJ%" -game -windowed -ResX=1600 -ResY=900 -nosplash
exit /b 0
:missing
echo UE 5.9 or the compiled Lakeside Cottage project is missing.
pause
exit /b 1
