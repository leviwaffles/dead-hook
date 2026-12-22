@echo off
rem Starts Dead Hook. Builds the game first if there is no build yet.
cd /d "%~dp0"
if exist "build\DeadHook.exe" goto run
if not exist ".engine\Godot_v4.8-stable_win64_console.exe" (
  echo No build found, and the Godot engine is missing from .engine. See README.md.
  exit /b 1
)
echo Building the game, about a minute...
if not exist build mkdir build
".engine\Godot_v4.8-stable_win64_console.exe" --headless --path . --export-release Windows build/DeadHook.exe >nul 2>&1
if not exist "build\DeadHook.exe" (
  echo The build failed. Run tools/export.sh in Git Bash to see why.
  exit /b 1
)
:run
start "" "build\DeadHook.exe"
