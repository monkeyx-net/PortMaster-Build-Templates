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

GAMEBINARY=opencan
GAMEDIR=/$directory/ports/opencan
: > "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

cd $GAMEDIR
chmod +x "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"

# The user's Worms 2 folder (Data, Weapons, ...) goes in worms2/; the game matches file names case-insensitively.
if [ ! -d "$GAMEDIR/worms2/Data" ] && [ ! -d "$GAMEDIR/worms2/data" ]; then
  pm_message "Copy your Worms 2 folder (with Data and Weapons) to ports/opencan/worms2/ and start OpenCan again."
  sleep 5
  pm_finish
  exit 1
fi

# Settings, teams, replays and progress
bind_directories ~/.config/opencan "$GAMEDIR/conf"

# OpenCan draws with winit + wgpu, so run it under Westonpack (X11 + EGL/GLES).
weston_dir=/tmp/weston
$ESUDO mkdir -p "${weston_dir}"
weston_runtime="weston_pkg_0.2"
if [ ! -f "$controlfolder/libs/${weston_runtime}.squashfs" ]; then
  if [ ! -f "$controlfolder/harbourmaster" ]; then
    pm_message "This port requires the latest PortMaster to run, please go to https://portmaster.games/ for more info."
    sleep 5
    exit 1
  fi
  $ESUDO $controlfolder/harbourmaster --quiet --no-check runtime_check "${weston_runtime}.squashfs"
fi
if [[ "$PM_CAN_MOUNT" != "N" ]]; then
  $ESUDO umount "${weston_dir}"
fi
$ESUDO mount "$controlfolder/libs/${weston_runtime}.squashfs" "${weston_dir}"

# The game reads the pad itself (gilrs, which takes SDL_GAMECONTROLLERCONFIG); gptokeyb adds the mouse
# for the weapon menu and map targets, and the hotkey exit.
$GPTOKEYB "$GAMEBINARY.${DEVICE_ARCH}" -c "./$GAMEBINARY.gptk" &
pm_platform_helper "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"

# wgpu's GL ES backend (Mali has no Vulkan) on crusty's X11; no error dialog (it would wait for a click).
$ESUDO env CRUSTY_BLOCK_INPUT=1 \
$weston_dir/westonwrap.sh headless noop kiosk crusty_x11egl \
WAYLAND_DISPLAY= WGPU_BACKEND=gl OPENCAN_NO_ERROR_DIALOG=1 \
SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig" \
$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH} --asset-root "$GAMEDIR/worms2"

$ESUDO $weston_dir/westonwrap.sh cleanup
if [[ "$PM_CAN_MOUNT" != "N" ]]; then
  $ESUDO umount "${weston_dir}"
fi
pm_finish
