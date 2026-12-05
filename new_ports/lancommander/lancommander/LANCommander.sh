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

GAMEBINARY=lancommander
GAMEDIR=/$directory/ports/lancommander
HANDOFF="$GAMEDIR/Data/handoff.txt"
: > "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

cd $GAMEDIR
chmod +x "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"
export LD_LIBRARY_PATH="$GAMEDIR/libs.${DEVICE_ARCH}:$LD_LIBRARY_PATH"

# The launcher keeps its data in ./Data. Install games to the port folder (SD card), not ~/Games.
mkdir -p "$GAMEDIR/Data" "$GAMEDIR/games"
[ -f "$GAMEDIR/Data/Settings.yml" ] || printf 'Games:\n  InstallDirectories:\n  - %s\n' "$GAMEDIR/games" > "$GAMEDIR/Data/Settings.yml"

# The launcher is an Avalonia (X11) app, so run it under Westonpack.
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

pm_platform_helper "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"

# Playing a game writes the arguments of the launcher's headless Run verb to $HANDOFF and closes it.
# The game then runs here, outside Westonpack, so it gets the screen; the headless launcher downloads
# and uploads saves, runs the game's scripts and records playtime. Then the launcher opens again.
while true; do
  rm -f "$HANDOFF"
  $GPTOKEYB "$GAMEBINARY.${DEVICE_ARCH}" -c "./$GAMEBINARY.gptk" &
  gptokeyb_pid=$!

  $ESUDO env CRUSTY_BLOCK_INPUT=1 WRAPPED_LIBRARY_PATH="$LD_LIBRARY_PATH" \
  $weston_dir/westonwrap.sh headless noop kiosk crusty_glx_gl4es \
  WAYLAND_DISPLAY= LANCOMMANDER_HANDOFF_FILE="$HANDOFF" \
  $GAMEDIR/$GAMEBINARY.${DEVICE_ARCH} --big-screen
  $ESUDO $weston_dir/westonwrap.sh cleanup

  # The game reads the gamepad itself: stop the launcher's key mapping so input is not doubled
  $ESUDO kill $gptokeyb_pid 2>/dev/null
  [ -s "$HANDOFF" ] || break
  mapfile -t run_args < "$HANDOFF"
  # Same user as the launcher above, which owns ./Data
  $ESUDO env LD_LIBRARY_PATH="$LD_LIBRARY_PATH" SDL_GAMECONTROLLERCONFIG="$SDL_GAMECONTROLLERCONFIG" \
  $GAMEDIR/$GAMEBINARY.${DEVICE_ARCH} "${run_args[@]}"
done

if [[ "$PM_CAN_MOUNT" != "N" ]]; then
  $ESUDO umount "${weston_dir}"
fi
pm_finish
