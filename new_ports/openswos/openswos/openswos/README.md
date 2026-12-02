# OpenSWOS

## Notes

[OpenSWOS](https://github.com/benbaker76/OpenSWOS) is *Sensible World of Soccer 96/97* rebuilt in C from the original Amiga game by Ben Baker and the OpenSWOS contributors (GPL-3.0-or-later): friendlies, leagues, cups, the career mode and online multiplayer (MULTIPLAYER on the main menu). Based on the PortMaster port by jhob101 in OpenSWOS's `packaging/portmaster`.

The port includes nothing from the original game. You need your own copy of *Sensible World of Soccer 96/97*: the PC version from [GOG](https://www.gog.com/en/game/sensible_world_of_soccer_9697), the Amiga version (the two `.adf` floppies, a `.hdf` or a WHDLoad `.lha`), or both.

1. Copy the GOG game's folder and/or the Amiga files to `ports/openswos/gamedata/`.
2. Launch the port. On the first run it makes the game data in `ports/openswos/assets/` with OpenSWOS's `swosdata` tool, with a message on screen.

To make the data again (after adding the other version, say), delete `ports/openswos/assets/`. An `assets` folder made by OpenSWOS Setup on a PC or Mac can be copied to `ports/openswos/assets/` instead.

Settings (`SWOS.ini`), saves and `SWOS.log` are in `ports/openswos/conf/`. The port starts in the Amiga style at 50 Hz; the DOS style runs at 70 Hz, so the launcher sets `SWOS_FRAME_SKIP=1` to keep its speed on 60 Hz screens.

## Controls

| Button | Action |
|--|--|
| D-pad / Left stick | Move |
| A | Fire |
| B | Fire/skip |
| Start | Pause |
| Select | Statistics |
| Y | Replay |
| X | Highlights |
| L2 | ESC |
| Select + Start | Exit |

Y is the instant replay, X the replay after the match, and L2 (ESC) quits the match. The game reads the gamepad itself; `openswos.gptk` only adds ESC on L2. The launcher shows the controls for 10 seconds before the game (any button skips).

## Compile

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from [benbaker76/OpenSWOS](https://github.com/benbaker76/OpenSWOS). The recipe folder [recipes/ports/openswos](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/openswos) holds `build.sh`, which fetches the pinned commit with its GGPO-X and swosgfx submodules, builds the game and `tools/swosdata`, and copies OpenSWOS's own data from `bin/`:

```sh
make ARM64=1 NETPLAY=1 SHADERCC=0 SWOS_SAVE_FORMAT_JSON_VERIFY=0 CC="gcc -fno-common"   # X86_64=1 on x86_64
make -C tools/swosdata
```
