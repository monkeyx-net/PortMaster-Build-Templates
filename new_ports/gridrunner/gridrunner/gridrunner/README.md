## Notes

Thanks to Jeff Minter and Llamasoft for Gridrunner (iOS, 2011) and for allowing its assets to be published, and to the [OpenMinotaur](https://github.com/Frogacuda/OpenMinotaur) project for reconstructing the Minotaur Project games in C++.

This is the standalone Gridrunner build on SDL2. It renders with the device's own OpenGL ES driver (ES 3, falling back to ES 2), so gl4es is not needed. Scores, achievements and settings are kept in `ports/gridrunner/conf/`.

Menu prompts name the buttons Nintendo-style (A = right face button). Set `MINO_PAD_LABELS` to `xbox` or `playstation` in `Gridrunner.sh` for other layouts.

## Controls

| Button | Action |
|--|--|
| D-Pad / Left Stick | Move |
| Bottom face button (hold) | Half speed; confirm in menus |
| Right face button / Select | Back |
| Start | Pause / resume |

The ship fires automatically.

## Compile

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from the `sdl2-portmaster` branch of [monkeyx-net/OpenMinotaur](https://github.com/monkeyx-net/OpenMinotaur/tree/sdl2-portmaster) (SDL2 shell and native GLES2 fallback on top of [Frogacuda/OpenMinotaur](https://github.com/Frogacuda/OpenMinotaur)). The recipe folder [recipes/ports/gridrunner](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/gridrunner) holds `build.sh`, which installs Python 3.12 with uv when the builder's Python is older than 3.10 (the asset generators need it) and runs:

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DMINO_STANDALONE_GAME=gridrunner -DMINO_SDL2=ON -DBUILD_TESTING=OFF
cmake --build build --target gridrunner
```
