@echo off
setlocal
cd /d "%~dp0"
set "PROJ=%~dp0style-lakeside"
set "SCENE=res://style_slice/style_slice.tscn"
set "GUI_EXE=%USERPROFILE%\.dsh\bin\godot4-dir\Godot_v4.8-stable_win64.exe"
set "CON_EXE=%USERPROFILE%\.dsh\bin\godot4-dir\Godot_v4.8-stable_win64_console.exe"

if exist "%GUI_EXE%" goto run_gui
if exist "%CON_EXE%" goto run_con
where godot >nul 2>nul
if errorlevel 1 goto missing

godot --path "%PROJ%" "%SCENE%" %*
if errorlevel 1 pause
exit /b %errorlevel%

:run_gui
if "%~1"=="" (
    start "" "%GUI_EXE%" --path "%PROJ%" "%SCENE%"
    exit /b 0
)
"%GUI_EXE%" --path "%PROJ%" "%SCENE%" %*
exit /b %errorlevel%

:run_con
if "%~1"=="" (
    start "" "%CON_EXE%" --path "%PROJ%" "%SCENE%"
    exit /b 0
)
"%CON_EXE%" --path "%PROJ%" "%SCENE%" %*
exit /b %errorlevel%

:missing
echo Godot 4.8 executable not found. Please install Godot 4.8 or add it to PATH.
pause
exit /b 1
