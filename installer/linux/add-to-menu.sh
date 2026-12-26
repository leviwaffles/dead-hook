#!/bin/sh
# Puts Dead Hook into the applications menu of the one who runs this. No password needed. "./add-to-menu.sh remove" takes it out again.
here="$(dirname "$(readlink -f "$0")")"
apps="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
entry="$apps/dead-hook.desktop"
if [ "$1" = "remove" ]; then rm -f "$entry"; echo "Dead Hook is out of the menu. The game folder and your save are still there."; exit 0; fi
mkdir -p "$apps" || exit 1
chmod +x "$here/play.sh" "$here/DeadHook.x86_64"
cat > "$entry" <<END
[Desktop Entry]
Type=Application
Name=Dead Hook
Comment=A tow truck driver, New York, 199X
Exec="$here/play.sh"
Path=$here
Icon=$here/icon.png
Terminal=false
Categories=Game;ActionGame;
END
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$apps" >/dev/null 2>&1
echo "Dead Hook is in the menu, under Games."
