## Notes

Thanks to Florian Berger for [foobillard](https://en.wikipedia.org/wiki/FooBillard), Holger Schaekel for FooBillard++, the band Zentriert ins Antlitz for the music, and [alrusdi/foobillardplus](https://github.com/alrusdi/foobillardplus) for keeping the source alive.

This build uses SDL2 and renders with the device's OpenGL ES 2.0 driver. The game reads the controller itself; gptokeyb only provides the hotkey exit. Screens smaller than 958x750 are scaled down as a whole and the menu font is made larger. Settings (`.foobillardrc`) and match history are kept in `ports/foobillardplus/conf/`.

## Controls

| Button | Action |
|--|--|
| D-pad | Aim / menus |
| Left stick | Aim / tilt view |
| Right stick | Fine aim, power |
| A | Shoot |
| B | Back, spin |
| X | Ball in hand |
| Y | Cue height |
| L1 | Power down |
| R1 | Power up |
| L2 | Zoom out |
| R2 | Zoom in |
| L3 | Bird view |
| R3 | Cue view |
| Select | Help |
| Start | Menu / back |
| Select + Start | Save and quit |

A shoots and selects in menus. Hold B and use a stick or the D-pad to set english (spin). Hold X to move the cue ball when you have ball in hand, and hold Y to raise or lower the cue butt. On the right stick, X is fine aim and Y is shot strength. The launcher shows this layout under Controls before the game starts.

## Compile

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from the `portmaster` branch of [monkeyx-net/foobillardplus](https://github.com/monkeyx-net/foobillardplus/tree/portmaster) (SDL2, CMake and an OpenGL ES 2.0 backend on top of [alrusdi/foobillardplus](https://github.com/alrusdi/foobillardplus)). The recipe folder [recipes/ports/foobillardplus](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/foobillardplus) holds `build.sh`, which runs the commands below and copies the binary and `data/` into the port:

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DFOO_PORTMASTER=ON
cmake --build build
```
