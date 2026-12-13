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
# Defaults: fullscreen; land/star/planet images loaded only when needed (less RAM on 1 GB devices);
# the larger (18 px) text in conversations and descriptions, as the UI is shrunk to fit small screens;
# a 150% UI zoom, which the game lowers to what fits (60% at 640x480, 120% at 1280x720, 150% at 1080p)
grep -q '^fullscreen' "$PREFS" 2>/dev/null || echo 'fullscreen 1' >> "$PREFS"
grep -q '^"Defer loading images"' "$PREFS" || echo '"Defer loading images" 1' >> "$PREFS"
grep -q '^"font size"' "$PREFS" || echo '"font size" 1' >> "$PREFS"
grep -q '^zoom' "$PREFS" || echo 'zoom 150' >> "$PREFS"

# Gamepad to keyboard and mouse: Endless Sky has no controller support
$GPTOKEYB "endless-sky.${DEVICE_ARCH}" -c "$GAMEDIR/endless-sky.gptk" &
pm_platform_helper "$GAMEDIR/endless-sky.${DEVICE_ARCH}"
SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig" ./endless-sky.${DEVICE_ARCH} -c "$GAMEDIR/conf"

pm_finish
