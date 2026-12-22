#!/bin/bash
# Parse-checks every script (fast, headless).
cd "$(dirname "$0")/.."; timeout ${1:-60} .engine/Godot_v4.8-stable_win64_console.exe --headless --path . --import 2>&1 | grep -E "SCRIPT ERROR|Parse Error|SHADER ERROR" -A1 | grep -vE "^--" | cut -c1-240 | head -${2:-24}
