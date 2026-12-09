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

GAMEBINARY=ge007
GAMEDIR=/$directory/ports/goldeneye
: > "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

cd $GAMEDIR

# The game only loads the US ROM as data/ge007.ntsc-final.z64; find it by SHA-1
ROM=data/ge007.ntsc-final.z64
if [ ! -f "$ROM" ]; then
  for f in *.z64 data/*.z64; do
    [ -f "$f" ] || continue
    if [ "$(sha1sum "$f" | cut -d' ' -f1)" = "abe01e4aeb033b6c0836819f549c791b26cfde83" ]; then
      mv "$f" "$ROM"
      break
    fi
  done
fi
if [ ! -f "$ROM" ]; then
  pm_show_error "Copy your US GoldenEye 007 ROM (.z64) to ports/goldeneye/data and launch the game again." --title "ROM missing"
  exit 1
fi

chmod +x "$GAMEBINARY.${DEVICE_ARCH}" "ge007-convert.${DEVICE_ARCH}"

# First run: convert the model and level data from the ROM into data/
if [ ! -f data/pcmodels-ntsc-final/pcmodels.bin ] || [ ! -f data/pccg-ntsc-final/pccg.bin ]; then
  pm_message "Converting the game data from your ROM. This only happens once." --title "First launch"
  if ! "./ge007-convert.${DEVICE_ARCH}" --rom "$ROM" --out "$GAMEDIR"; then
    pm_show_error "The ROM could not be converted, see ports/goldeneye/log.txt." --title "Conversion failed"
    exit 1
  fi
fi

# GLES renderer (libmali has no desktop GL); GE_FAKE_LOWEND: the game's 1.0x draw distance, no-MSAA defaults
if [ "$DEVICE_ARCH" = "aarch64" ]; then
  GLARGS="--gl-version 3.0es"
  export GE_FAKE_LOWEND=1
fi

$GPTOKEYB "$GAMEBINARY.${DEVICE_ARCH}" -c "./$GAMEBINARY.gptk" &
pm_platform_helper "$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}"
SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig" ./$GAMEBINARY.${DEVICE_ARCH} $GLARGS
pm_finish
