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

GAMEDIR="/$directory/ports/endlesssky"

cd "$GAMEDIR"
: > "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

$ESUDO chmod +x "$GAMEDIR/endless-sky.${DEVICE_ARCH}"

# Extract the game files (assets<N>.tar.gz) on first run and after an update
if compgen -G "assets*.tar.gz" > /dev/null || [[ ! -d data ]]; then
  $ESUDO rm -rf data images sounds shaders
  source $controlfolder/runtimes/"love_11.5"/love.txt
  $LOVE_RUN "$GAMEDIR/extract" assets*.tar.gz || exit 1
  $ESUDO rm -f assets*.tar.gz
fi

# Saves, pilots, plugins and preferences go to conf/ (-c)
mkdir -p "$GAMEDIR/conf"
PREFS="$GAMEDIR/conf/preferences.txt"
# Defaults: fullscreen; sprites halved and land/star/planet images loaded when needed (2.4 GB at full size)
grep -q '^fullscreen' "$PREFS" 2>/dev/null || echo 'fullscreen 1' >> "$PREFS"
grep -q '^"Reduce large graphics"' "$PREFS" || echo '"Reduce large graphics" 2' >> "$PREFS"
grep -q '^"Defer loading images"' "$PREFS" || echo '"Defer loading images" 1' >> "$PREFS"

# 1 GB devices: decode big images (stars, backgrounds) at up to 1/8 size, longest side 1024 (build.sh patch)
[ "$(awk '/MemTotal/ { print $2 }' /proc/meminfo)" -lt 1572864 ] && export ES_IMAGE_MAX_SIZE=1024

# Gamepad to keyboard and mouse: Endless Sky has no controller support
$GPTOKEYB "endless-sky.${DEVICE_ARCH}" -c "$GAMEDIR/endless-sky.gptk" &
pm_platform_helper "$GAMEDIR/endless-sky.${DEVICE_ARCH}"
SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig" ./endless-sky.${DEVICE_ARCH} -c "$GAMEDIR/conf"

pm_finish
