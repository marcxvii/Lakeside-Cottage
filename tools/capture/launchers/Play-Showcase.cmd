@echo off
cd /d "%~dp0..\..\.." || exit /b 1
python -B -c "import subprocess, sys; sys.path.insert(0, 'tools/capture'); import review; raise SystemExit(subprocess.call([review.executable('godot'), '--path', 'godot-lakeside', '--', '--showcase']))"
pause
