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

GAMEBINARY=SpaceCadetPinball
GAMEDIR=/$directory/ports/fulltiltpinball
: > "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

cd $GAMEDIR
chmod +x "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"

# The game data is not included: the CADET, DRAGON and PIRATES folders from the CD go in the port folder
if [ -z "$(find CADET DRAGON PIRATES PIRATE -maxdepth 1 -iname '*.dat' 2>/dev/null)" ]; then
  pm_message "Copy the CADET, DRAGON and/or PIRATES folders from your Full Tilt! Pinball CD to ports/fulltiltpinball/"
  sleep 5
  pm_finish
  exit 1
fi

# Settings and high scores; hide the menu bar on the first run (L2 shows it)
mkdir -p "$GAMEDIR/conf"
bind_directories "$XDG_DATA_HOME/SpaceCadetPinball" "$GAMEDIR/conf"
[ -f "$GAMEDIR/conf/imgui_pb.ini" ] || printf '[Pinball][Settings]\nShowMenu=0\n' > "$GAMEDIR/conf/imgui_pb.ini"

$GPTOKEYB "$GAMEBINARY.${DEVICE_ARCH}" -c "./$GAMEBINARY.gptk" &
pm_platform_helper "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"
SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig" ./$GAMEBINARY.${DEVICE_ARCH} -fullscreen
pm_finish
