## Notes

Thanks to Florian Berger for [foobillard](https://en.wikipedia.org/wiki/FooBillard), Holger Schaekel for FooBillard++, the band Zentriert ins Antlitz for the music, and [alrusdi/foobillardplus](https://github.com/alrusdi/foobillardplus) for keeping the source alive.

This build uses SDL2 and renders with the device's OpenGL ES 2.0 driver. The game reads the controller itself; gptokeyb only provides the hotkey exit. Screens smaller than 958x750 are scaled down as a whole and the menu font is made larger. Settings (`.foobillardrc`) and match history are kept in `ports/foobillardplus/conf/`.

## Controls

| Button | Action |
|--|--|
| D-Pad / Left Stick | Navigate menus; aim and tilt the view |
| Right Stick | X: fine aim, Y: shot strength |
| A | Select / shoot |
| B | Back; hold for english (spin) with stick or D-Pad |
| X | Hold: move the cue ball (ball in hand) |
| Y | Hold: raise or lower the cue butt |
| L1 / R1 | Shot strength down / up |
| L2 / R2 | Zoom out / in |
| L3 / R3 | Bird view / cue view |
| Select | Help screen |
| Start | Game menu; back in menus |
| Select + Start | Save settings and quit |

## Compile

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from the `claude/portmaster` branch of [monkeyx-net/foobillardplus](https://github.com/monkeyx-net/foobillardplus/tree/claude/portmaster) (SDL2, CMake and an OpenGL ES 2.0 backend on top of [alrusdi/foobillardplus](https://github.com/alrusdi/foobillardplus)). The recipe folder [recipes/ports/foobillardplus](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/foobillardplus) holds `build.sh`, which runs the commands below and copies the binary and `data/` into the port:

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DFOO_PORTMASTER=ON
cmake --build build
```
