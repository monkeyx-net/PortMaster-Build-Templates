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

GAMEBINARY=si
GAMEDIR=/$directory/ports/sip2
exec > >(tee "$GAMEDIR/log.txt") 2>&1

cd $GAMEDIR

# Game data ships as assets.tar.gz; extract on first run and after an update. extract/ (shared
# Love2D include) shows a message while it works and the error if it fails. It runs before
# libgl_*.txt, whose gl4es would replace Love2D's GL. libs.aarch64 has Love2D's libtheoradec.
if [[ -f assets.tar.gz || ! -d assets ]]; then
  export LD_LIBRARY_PATH="$GAMEDIR/libs.${DEVICE_ARCH}:$LD_LIBRARY_PATH"
  source $controlfolder/runtimes/"love_11.5"/love.txt
  [[ -d assets ]] && $ESUDO rm -rf assets
  $LOVE_RUN "$GAMEDIR/extract" assets.tar.gz || exit 1
  $ESUDO rm -f assets.tar.gz
fi

if [ -f "${controlfolder}/libgl_${CFW_NAME}.txt" ]; then
  source "${controlfolder}/libgl_${CFW_NAME}.txt"
else
  source "${controlfolder}/libgl_default.txt"
fi
controls/controls.${DEVICE_ARCH} controls/controls.png

$GPTOKEYB "$GAMEBINARY.${DEVICE_ARCH}" -c "./$GAMEBINARY.gptk" &
pm_platform_helper "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"
SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig" ./$GAMEBINARY.${DEVICE_ARCH}
pm_finish
