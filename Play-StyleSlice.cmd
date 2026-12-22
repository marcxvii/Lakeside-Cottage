@echo off
chcp 65001 >nul
setlocal
set "ROOT=%~dp0"
set "PROJ=%ROOT%style-lakeside"
set "SCENE=res://style_slice/style_slice.tscn"
set "GUI_EXE=C:\Users\markx\.dsh\bin\godot4-dir\Godot_v4.8-stable_win64.exe"
set "CON_EXE=C:\Users\markx\.dsh\bin\godot4-dir\Godot_v4.8-stable_win64_console.exe"

if exist "%GUI_EXE%" (
    start "" "%GUI_EXE%" --path "%PROJ%" "%SCENE%"
    exit /b 0
)
if exist "%CON_EXE%" (
    start "" "%CON_EXE%" --path "%PROJ%" "%SCENE%"
    exit /b 0
)
where godot >nul 2>nul
if %errorlevel%==0 (
    start "" godot --path "%PROJ%" "%SCENE%"
    exit /b 0
)

echo 未找到 Godot 4.8 可执行文件，请先安装 Godot 4.8 或将其加入 PATH。
pause
exit /b 1
