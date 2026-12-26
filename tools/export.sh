#!/bin/bash
# Builds the game for both systems from the same code: build/DeadHook.exe, and build/DeadHook-Linux-<version>.tar.gz with a start script and a
# menu entry. Neither needs Godot to run. tools/export.sh windows  or  tools/export.sh linux  builds just one.
cd "$(dirname "$0")/.."; mkdir -p build/linux; V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot); W=${1:-both}
G=.engine/Godot_v4.8-stable_win64_console.exe; say() { grep -E "ERROR|WARNING|rror:|savepack|DONE" | cut -c1-220 | sort | uniq -c | tail -20; }
.cache/venv/Scripts/python tools/check-case.py || exit 1
[ $W = linux ] || $G --headless --path . --export-release Windows build/DeadHook.exe 2>&1 | say
if [ $W != windows ]; then
  if [ ! -f .engine/tpl/linux_release.x86_64 ]; then echo "No Linux template (.engine/tpl/linux_release.x86_64), so no Linux build"; else
    rm -f build/linux/DeadHook.x86_64; $G --headless --path . --export-release Linux build/linux/DeadHook.x86_64 2>&1 | say
    .cache/venv/Scripts/python tools/pack-linux.py "$V"
  fi
fi; ls -la build | tail -8
