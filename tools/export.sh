#!/bin/bash
# Builds build/DeadHook.exe, a standalone Windows game (no Godot needed to run it).
cd "$(dirname "$0")/.."; mkdir -p build; .engine/Godot_v4.8-stable_win64_console.exe --headless --path . --export-release Windows build/DeadHook.exe 2>&1 | grep -E "ERROR|WARNING|rror:|savepack|DONE" | cut -c1-220 | sort | uniq -c | tail -20; ls -la build
