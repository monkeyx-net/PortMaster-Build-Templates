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

GAMEBINARY=gridrunner
GAMEDIR=/$directory/ports/gridrunner
: > "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

cd $GAMEDIR
chmod +x "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"

# Fullscreen on X11/Wayland CFWs (KMSDRM is always fullscreen).
export MINO_FULLSCREEN=1
# Menu prompts name the buttons as printed on most handhelds (A = right face button).
export MINO_PAD_LABELS=nintendo

# gptokeyb only provides the hotkey exit: the game reads the pad itself.
$GPTOKEYB "$GAMEBINARY.${DEVICE_ARCH}" &
pm_platform_helper "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"
# --gles: native OpenGL ES 3 context, falling back to ES 2. Saves go to conf/.
SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig" ./$GAMEBINARY.${DEVICE_ARCH} --gles --data-dir "$GAMEDIR/conf" \
  --window "${DISPLAY_WIDTH}x${DISPLAY_HEIGHT}"
pm_finish
