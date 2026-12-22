#!/bin/bash
# Builds build/DeadHook-Setup-<version>.exe from the current build/DeadHook.exe. Run tools/export.sh first if the game changed.
cd "$(dirname "$0")/.."; V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
[ -f build/DeadHook.exe ] || { echo "No build/DeadHook.exe. Run tools/export.sh first."; exit 1; }
"$LOCALAPPDATA/Programs/Inno Setup 6/ISCC.exe" -Q "-DVersion=$V" installer/DeadHook.iss; ls -la build
