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

# Launcher (Love2D): graphics preset, controls, resolution, interface and cursor size, frame
# rate, cutscenes (in conf/settings.ini) and mouse speed (in opend2k.cfg)
rm -f "$GAMEDIR/launch.cfg"
source $controlfolder/runtimes/"love_11.5"/love.txt
$LOVE_RUN "$GAMEDIR/launcher" "$GAMEDIR/conf/settings.ini" "$GAMEDIR/launch.cfg"

# Continue only if the user chose Play (launcher writes LAUNCHER_PLAY=1 to launch.cfg)
if ! grep -qx "LAUNCHER_PLAY=1" "$GAMEDIR/launch.cfg" 2>/dev/null; then
  pm_finish
  exit 0
fi

[ -f "$GAMEDIR/opend2k.cfg" ] && source "$GAMEDIR/opend2k.cfg"
sed -i "s/^mouse_scale = .*/mouse_scale = ${MOUSE_SCALE:-6144}/" "$GAMEDIR/d2k.gptk"
# A graphics preset changed in the launcher sets all of its options; the game saves them
PRESET=()
if [ -f "$GAMEDIR/conf/apply_preset" ]; then
  PRESET=(--graphics-preset "$(cat "$GAMEDIR/conf/apply_preset")")
  rm -f "$GAMEDIR/conf/apply_preset"
fi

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
./d2k.${DEVICE_ARCH} --user-dir "$GAMEDIR/conf" --window "${DISPLAY_WIDTH}x${DISPLAY_HEIGHT}" "${PRESET[@]}"

pm_finish
