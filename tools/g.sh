#!/bin/bash
# Runs Godot for tests: window parked off-screen, never focused. usage: tools/g.sh <timeout s> [godot args] -- [game args]
T=$1; shift; cd "$(dirname "$0")/.."
G=.engine/Godot_v4.8-stable_win64_console.exe
timeout $T $G --path . --windowed --position -6000,-6000 --resolution ${RES:-1920x1080} --disable-vsync "$@" 2>&1 | grep -vE "^Godot Engine|^Vulkan|^$|^D3D12|OpenGL API"
