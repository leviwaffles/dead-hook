#!/bin/sh
# Starts Dead Hook. Needs a 64-bit PC, a graphics card with Vulkan, and nothing else.
cd "$(dirname "$(readlink -f "$0")")" || exit 1
[ -x ./DeadHook.x86_64 ] || chmod +x ./DeadHook.x86_64
exec ./DeadHook.x86_64 "$@"
