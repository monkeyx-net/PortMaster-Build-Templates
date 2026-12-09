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

GAMEBINARY=rally
GAMEDIR=/$directory/ports/rallychampionship
: > "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

cd $GAMEDIR
chmod +x "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"

# The original game is not included: RAL.EXE, files/ and var/ (which also holds the saves) go in game/
if [ ! -f "$GAMEDIR/game/RAL.EXE" ] || [ ! -d "$GAMEDIR/game/files" ]; then
  pm_message "Copy RAL.EXE, files/ and var/ from your Rally Championship to ports/rallychampionship/game/"
  sleep 5
  pm_finish
  exit 1
fi

# gptokeyb only provides the hotkey exit: no key mapping, the game reads the pad.
$GPTOKEYB "$GAMEBINARY.${DEVICE_ARCH}" &
pm_platform_helper "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"
SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig" ./$GAMEBINARY.${DEVICE_ARCH} --assets game
pm_finish
