@echo off
setlocal
cd /d "%~dp0"
set "UE_EXE=D:\ue5.9\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe"
set "PROJ=%~dp0unreal-lakeside\LakesideCottageUE.uproject"
if not exist "%UE_EXE%" goto missing
if not exist "%PROJ%" goto missing
if not exist "%~dp0unreal-lakeside\Binaries\Win64\UnrealEditor-LakesideCottageUE.dll" goto missing
rem Windowed 800x450 by default (half the previous window, producer
rem request 2026-12-23): drag the window corners to resize while
rem playing; Alt+Enter toggles fullscreen; Esc releases the mouse
rem (click or Esc again to recapture). Internal render height equals
rem the window height up to 1440p via the project AutoScreenPercentage
rem curve in DefaultEngine.ini, so a bigger window is sharper and
rem slower, a smaller window faster. If the entry still opens
rem fullscreen or at the wrong size, the machine-local
rem Saved\Config\WindowsEditor\GameUserSettings.ini (FullscreenMode /
rem ResolutionSize) is stale -- delete that file and relaunch.
rem NOTE: this file must keep CRLF line endings; cmd.exe mangles LF-only
rem batch files (enforced by .gitattributes eol=crlf for *.cmd).
start "" "%UE_EXE%" "%PROJ%" -game -windowed -ResX=800 -ResY=450 -nosplash
exit /b 0
:missing
echo UE 5.9 or the compiled Lakeside Cottage project is missing.
pause
exit /b 1
