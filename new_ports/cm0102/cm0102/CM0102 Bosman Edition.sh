#!/bin/bash

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}

if [ -d "/opt/system/Tools/PortMaster/" ]; then
  controlfolder="/opt/system/Tools/PortMaster"
elif [ -d "/opt/tools/PortMaster/" ]; then
  controlfolder="/opt/tools/PortMaster"
elif [ -d "$XDG_DATA_HOME/PortMaster/" ]; then
  controlfolder="$XDG_DATA_HOME/PortMaster"
else
  controlfolder="/roms/ports/PortMaster"
fi

source $controlfolder/control.txt

[ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"
get_controls

GAMEBINARY=cm0102
GAMEDIR=/$directory/ports/cm0102
: > "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

cd $GAMEDIR
chmod +x "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"

# The game files are not included: the game folder of a Bosman Edition download goes in ports/cm0102/game
if [ ! -f "$GAMEDIR/game/cm0102.exe" ]; then
  pm_message "Copy the game folder of CM 01/02 Bosman Edition (with cm0102.exe) to ports/cm0102/game/"
  sleep 5
  pm_finish
  exit 1
fi

# Saves and settings; the 800x600 classic layout fits handheld screens better than widescreen
mkdir -p "$GAMEDIR/saves"
bind_directories "$XDG_DATA_HOME/cm0102" "$GAMEDIR/saves"
[ -f "$GAMEDIR/saves/settings.txt" ] || echo "display = classic" > "$GAMEDIR/saves/settings.txt"

# The pointer moves in pixels: faster on wide screens so it crosses them in the same time
if [ "${DISPLAY_WIDTH:-640}" -gt 1280 ]; then
  sed -i "s/^deadzone_scale = .*/deadzone_scale = 18/" "$GAMEDIR/cm0102.ini"
fi

$GPTOKEYB2 "$GAMEBINARY.${DEVICE_ARCH}" -c "./$GAMEBINARY.ini" &
pm_platform_helper "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"
SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig" ./$GAMEBINARY.${DEVICE_ARCH} --game "$GAMEDIR/game"
pm_finish
