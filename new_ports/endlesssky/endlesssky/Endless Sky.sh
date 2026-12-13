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

# libs.aarch64 has libtheoradec for Love2D (the extractor and the launcher), which AmberELEC lacks
export LD_LIBRARY_PATH="$GAMEDIR/libs.${DEVICE_ARCH}:$LD_LIBRARY_PATH"
source $controlfolder/runtimes/"love_11.5"/love.txt

# Extract the game files (assets<N>.tar.gz) on first run and after an update
if compgen -G "assets*.tar.gz" > /dev/null || [[ ! -d data ]]; then
  $ESUDO rm -rf data images sounds shaders plugins
  $LOVE_RUN "$GAMEDIR/extract" assets*.tar.gz || exit 1
  $ESUDO rm -f assets*.tar.gz
fi

# Saves, pilots, plugins and preferences go to conf/ (-c)
mkdir -p "$GAMEDIR/conf"
PREFS="$GAMEDIR/conf/preferences.txt"
grep -q '^fullscreen' "$PREFS" 2>/dev/null || echo 'fullscreen 1' >> "$PREFS"

# Launcher (Love2D): interface and text size, flight view, memory options (written to
# preferences.txt, defaults in launcher/config.lua) and the controls image
rm -f "$GAMEDIR/launch.cfg"
$LOVE_RUN "$GAMEDIR/launcher" "$PREFS" "$GAMEDIR/launch.cfg"
# Continue only if the user chose Play (launcher writes LAUNCHER_PLAY=1 to launch.cfg)
if ! grep -qx "LAUNCHER_PLAY=1" "$GAMEDIR/launch.cfg" 2>/dev/null; then
  pm_finish
  exit 0
fi

# Gamepad to keyboard and mouse: Endless Sky has no controller support
$GPTOKEYB "endless-sky.${DEVICE_ARCH}" -c "$GAMEDIR/endless-sky.gptk" &
pm_platform_helper "$GAMEDIR/endless-sky.${DEVICE_ARCH}"
SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig" ./endless-sky.${DEVICE_ARCH} -c "$GAMEDIR/conf"

pm_finish
