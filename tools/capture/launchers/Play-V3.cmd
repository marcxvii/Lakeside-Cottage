@echo off
cd /d "%~dp0..\..\.." || exit /b 1
python -B tools\capture\trial_v3.py
pause
