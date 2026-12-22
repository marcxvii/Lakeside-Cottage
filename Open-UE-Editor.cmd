@echo off
setlocal
cd /d "%~dp0"
set "UE_EXE=D:\ue5.9\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe"
set "PROJ=%~dp0unreal-lakeside\LakesideCottageUE.uproject"
set "PORT=8090"

if not exist "%UE_EXE%" (
    echo UE 5.9 editor not found at: %UE_EXE%
    pause
    exit /b 1
)
if not exist "%PROJ%" (
    echo Project file not found at: %PROJ%
    pause
    exit /b 1
)

start "" "%UE_EXE%" "%PROJ%" -ModelContextProtocolPort=%PORT%
exit /b 0
