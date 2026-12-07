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

GAMEDIR=/$directory/ports/lancommander
PLAY="$GAMEDIR/conf/play.sh"
: > "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

cd $GAMEDIR
source $controlfolder/runtimes/"love_11.5"/love.txt

# Play writes $PLAY and closes the launcher; the game runs here, then the launcher syncs its save
while true; do
  rm -f "$PLAY"
  pm_platform_helper "$LOVE_BINARY"
  $LOVE_RUN "$GAMEDIR/launcher" "$GAMEDIR"
  [ -f "$PLAY" ] || break

  source "$PLAY"
  cd "$GAME_DIR" || continue
  # keeps the server's play session alive while the game runs. SDL would turn the kill below into
  # a quit event that the busy keepalive never reads, leaving it (and the session) running
  SDL_NO_SIGNAL_HANDLERS=1 $LOVE_RUN "$GAMEDIR/launcher" "$GAMEDIR" --keepalive &
  keepalive_pid=$!
  chmod +x "$GAME_EXE"
  # The game reads the gamepad itself; gptokeyb only provides the exit hotkey
  $GPTOKEYB "$(basename "$GAME_EXE")" &
  gptokeyb_pid=$!
  pm_platform_helper "$GAME_EXE"
  SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig" "$GAME_EXE" "${GAME_ARGS[@]}"
  $ESUDO kill $gptokeyb_pid 2>/dev/null
  kill $keepalive_pid 2>/dev/null
  cd $GAMEDIR
done

pm_finish
