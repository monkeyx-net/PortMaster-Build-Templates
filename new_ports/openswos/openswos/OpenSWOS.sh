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

GAMEBINARY=SWOS
GAMEDIR=/$directory/ports/openswos
: > "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

cd $GAMEDIR
$ESUDO chmod +x "$GAMEBINARY.${DEVICE_ARCH}" "swosdata.${DEVICE_ARCH}"

export LD_LIBRARY_PATH="$GAMEDIR/libs.${DEVICE_ARCH}:$LD_LIBRARY_PATH"
# SWOS.ini, saves and SWOS.log live in ~/.swos
bind_directories ~/.swos "$GAMEDIR/conf"
export SWOS_ASSETS="$GAMEDIR/assets"
# DOS style runs at 70 Hz: show 6 frames in 7 on 60 Hz screens instead of running slow
export SWOS_FRAME_SKIP=1

source $controlfolder/runtimes/"love_11.5"/love.txt

# swosdata makes the game data in assets/ from the player's copy of SWOS in gamedata/
# (the GOG PC game, Amiga .adf disks, ...). An assets/ folder made by OpenSWOS Setup works too.
if ! grep -q "^teams = [0-9]" assets/ASSETS.ini 2>/dev/null; then
  if [ -z "$(ls -A gamedata | grep -v '^README.txt$')" ]; then
    pm_message "No game data! Copy your Sensible World of Soccer 96/97 files to ports/openswos/gamedata/ (see README.txt there)"
    sleep 5
    pm_finish
    exit 0
  fi
  mkdir -p assets
  $LOVE_RUN "$GAMEDIR/extract" --text "Making the game data from your copy of SWOS..." \
    --run "./swosdata.${DEVICE_ARCH} --scan gamedata --out assets && grep -q '^teams = [0-9]' assets/ASSETS.ini" || exit 1
fi

# Controls screen for 10 seconds (any button skips)
$LOVE_RUN controls/controls.love controls/controls.png 10 $DISPLAY_WIDTH $DISPLAY_HEIGHT

# The game reads the gamepad itself; see openswos.gptk
$GPTOKEYB "$GAMEBINARY.${DEVICE_ARCH}" -c "./openswos.gptk" &
pm_platform_helper "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"
SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig" ./$GAMEBINARY.${DEVICE_ARCH} --fullscreen
pm_finish
