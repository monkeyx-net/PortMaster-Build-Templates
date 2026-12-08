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

GAMEBINARY=opentennis
GAMEDIR=/$directory/ports/opentennis
: > "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

cd $GAMEDIR
chmod +x "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"

# The game keeps disc.pack (the imported disc), settings.txt, mods/ and saves in its own folder.
# First start: import the user's ISO from baseiso/ (there is no file picker on these systems).
if [ ! -f "$GAMEDIR/disc.pack" ]; then
  mkdir -p "$GAMEDIR/baseiso"
  iso=$(ls "$GAMEDIR"/baseiso/*.[iI][sS][oO] 2>/dev/null | head -n 1)
  if [ -z "$iso" ]; then
    pm_message "Put your Hot Shots Tennis disc image (.iso) in ports/opentennis/baseiso/ and start OpenTennis again."
    sleep 5
    pm_finish
    exit 1
  fi
  set -- --import "$iso"
fi

# 1 GB devices (RK3326, H700): lighter first-run graphics, else the game's Auto picks Potato with 25% meshes
if [ ! -f "$GAMEDIR/settings.txt" ] && [ "${DEVICE_RAM:-2}" -le 1 ]; then
  cp "$GAMEDIR/settings-1gb.txt" "$GAMEDIR/settings.txt"
fi

# Launcher (Love2D): frame rate and vsync (kept in settings.txt), the controls image, Play
export LD_LIBRARY_PATH="$GAMEDIR/libs.${DEVICE_ARCH}:$LD_LIBRARY_PATH"
rm -f "$GAMEDIR/launch.cfg"
source $controlfolder/runtimes/"love_11.5"/love.txt
$LOVE_RUN "$GAMEDIR/launcher" "$GAMEDIR/settings.txt" "$GAMEDIR/launch.cfg"
if ! grep -qx "LAUNCHER_PLAY=1" "$GAMEDIR/launch.cfg" 2>/dev/null; then
  pm_finish
  exit 0
fi

# 1 GB devices (RK3326, H700): don't precompile every recorded shader pipeline in the menu (~1 s each on a Mali-G31
# with no GL shader cache: 35 s+ per launch); they compile as the match first needs them
[ "${DEVICE_RAM:-2}" -le 1 ] && export HST_PREWARM=0

# Mali GPUs need wgpu's GL ES backend; the game reads the pad itself through SDL.
export WGPU_BACKEND=gl
# Linked shader programs kept between runs (the GL drivers keep none): only the first run compiles them
export WGPU_GL_PROGRAM_CACHE="$GAMEDIR/cache/gl"
# WebGL2 limits under a compositor too (ROCKNIX sway): Mali GL ES has no vertex storage buffers for Bevy's full path
# (the framebuffer/KMS path already uses them)
export HST_WEBGL2=1
# glibc keeps a malloc arena per thread and rarely gives freed memory back; two arenas keep the game's RAM lower
export MALLOC_ARENA_MAX=2
# ~43 ms audio periods: at upstream's 512 frames ALSA underruns on slow handhelds and AmberELEC's can't recover
export AUDIO_FRAMES=2048
# Without a udev daemon SDL finds no pads unless it scans /dev/input itself.
[ -e /run/udev/control ] || export SDL_JOYSTICK_DISABLE_UDEV=1

# gptokeyb only provides the hotkey exit: no key mapping, the game reads the pad.
$GPTOKEYB "$GAMEBINARY.${DEVICE_ARCH}" &
pm_platform_helper "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"
SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig" ./$GAMEBINARY.${DEVICE_ARCH} "$@"
pm_finish
