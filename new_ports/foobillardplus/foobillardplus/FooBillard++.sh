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

GAMEBINARY=foobillardplus
GAMEDIR=/$directory/ports/foobillardplus
: > "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

cd $GAMEDIR
chmod +x "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"

# Game data ships as assets.tar.gz; extract on first run and after an update
if [[ -f assets.tar.gz || ! -d data ]]; then
  $ESUDO rm -rf data
  source $controlfolder/runtimes/"love_11.5"/love.txt
  export LD_LIBRARY_PATH="$GAMEDIR/libs.${DEVICE_ARCH}:$LD_LIBRARY_PATH"
  $LOVE_RUN "$GAMEDIR/extract" assets.tar.gz || exit 1
  $ESUDO rm -f assets.tar.gz
fi

# Settings and match history are written to $HOME; keep them in conf/.
mkdir -p "$GAMEDIR/conf/foobillardplus-data"
touch "$GAMEDIR/conf/.foobillardrc"
bind_files ~/.foobillardrc "$GAMEDIR/conf/.foobillardrc"
bind_directories ~/foobillardplus-data "$GAMEDIR/conf/foobillardplus-data"

# gptokeyb only provides the hotkey exit: the game reads the pad itself.
$GPTOKEYB "$GAMEBINARY.${DEVICE_ARCH}" &
pm_platform_helper "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"
SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig" ./$GAMEBINARY.${DEVICE_ARCH}
pm_finish
