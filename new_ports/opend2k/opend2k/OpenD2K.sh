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

# Set variables
GAMEDIR="/$directory/ports/opend2k"

# Exports
export LD_LIBRARY_PATH="$GAMEDIR/libs.${DEVICE_ARCH}":$LD_LIBRARY_PATH
export SDL_GAMECONTROLLERCONFIG=$sdl_controllerconfig
# The game's data page looks here for "Dune 2000 Gruntmods Edition*.exe" and offers to unpack it
export D2K_DOWNLOADS_DIR="$GAMEDIR"

# CD and set log
cd $GAMEDIR
: > "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1
$ESUDO chmod +x "$GAMEDIR/d2k.${DEVICE_ARCH}"

# Settings, saves and the unpacked game data go to conf/ (--user-dir). First start: the original
# 1998 graphics, full screen
mkdir -p "$GAMEDIR/conf"
[ -f "$GAMEDIR/conf/settings.ini" ] || printf 'graphics=original\ngraphicsPreset=original\nfullscreen=1\n' > "$GAMEDIR/conf/settings.ini"

# libSDL3 is the SDL3-on-SDL2 shim: hand the CFW's driver choice to SDL2 and run SDL3 on it
if [ -n "$SDL_VIDEODRIVER" ]; then
  export SDL3SHIM_SDL2_VIDEODRIVER="$SDL_VIDEODRIVER" SDL_VIDEODRIVER=sdl2
fi
if [ -n "$SDL_AUDIODRIVER" ]; then
  export SDL3SHIM_SDL2_AUDIODRIVER="$SDL_AUDIODRIVER" SDL_AUDIODRIVER=sdl2
fi

# Run the game (--window: a window of the screen's size; the default 1280x800 is drawn off-centre)
$GPTOKEYB "d2k.${DEVICE_ARCH}" -c "d2k.gptk" &
pm_platform_helper "d2k.${DEVICE_ARCH}" >/dev/null
./d2k.${DEVICE_ARCH} --user-dir "$GAMEDIR/conf" --window "${DISPLAY_WIDTH}x${DISPLAY_HEIGHT}"

pm_finish
