DEAD HOOK for Linux

To play:          ./play.sh
In the menu:      ./add-to-menu.sh           (take it out again: ./add-to-menu.sh remove)
To update:        unpack the new folder over this one. Your save is not in here.
Your save:        ~/.local/share/DeadHook   (or $XDG_DATA_HOME/DeadHook)

Needs a 64-bit PC and a graphics card with Vulkan. On most systems that is there already;
if the game says it finds no Vulkan, install the driver package for your card
(mesa-vulkan-drivers for AMD and Intel, the vendor's driver for NVIDIA).

To host a game on the local network, let the UDP ports 24198 and 24199 through a firewall
if you have one. With ufw:  sudo ufw allow 24198:24199/udp
Windows and Linux players can join each other as long as everybody has the same version.
