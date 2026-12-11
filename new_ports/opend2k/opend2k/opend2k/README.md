## Notes

### Information

[OpenD2K](https://github.com/OpenD2K/opend2k) is a native, open-source rebuild of Dune 2000 (Westwood, 1998). It plays the original game from the original game files with the original rules: all three campaigns, skirmish against the original computer player, the original menus, sounds, music and cutscenes. The port starts in the original 1998 graphics; Enhanced 2D can be chosen in the launcher. The 3D mode needs Vulkan and is not available in this port.

### Installation

OpenD2K contains no game data. Download the free [Dune 2000 Gruntmods Edition](https://gruntmods.com/dune_2000_gruntmods_edition/) installer (`Dune 2000 Gruntmods Edition <version>.exe`) and copy it into `ports/opend2k`. On the first start the game shows "Found: ... - Unpack": choose it and wait until the game data is unpacked (once, into `ports/opend2k/conf`). The `.exe` can be deleted afterwards. A `Dune 2000` folder from an existing installation copied into `ports/opend2k` works too.

Settings, saves and the unpacked data are in `ports/opend2k/conf`; delete `conf/settings.ini` to reset the settings. Logs are written to `ports/opend2k/log.txt` and `conf/opend2k.log`; please include them when reporting an issue.

### Launcher

A settings launcher opens before the game: graphics (Original or Enhanced 2D), controls (Original or Modern), render resolution, interface and cursor size, frame rate limit, cutscenes and mouse speed, and the controls image. Choose Play, or wait for it to start the game. Changing Graphics applies that preset's options on the next start; the game's own Options menu has the rest.

### Controls

Hold L1 (Ctrl) and press A to force attack, R1 (Alt) and A to force move, L2 (Shift) and A to add to the selection. X stops (S), Y deploys an MCV (D), R2 centres on the base (H). Select opens the menu (Esc).

### Thanks

- The OpenD2K contributors for the rebuild
- Gruntmods for the Gruntmods Edition
- Intelligent Games and Westwood Studios for Dune 2000
- Port by monkeyx

## Controls

| Button | Action |
|--|--|
| Left stick | Mouse |
| D-pad | Scroll |
| Right stick | Scroll |
| A | Click |
| B | R-click |
| X | Stop |
| Y | Deploy |
| L1 | Ctrl |
| R1 | Alt |
| L2 | Shift |
| R2 | Base |
| Select | Esc |
| Start | Enter |

## Compile

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from [OpenD2K/opend2k](https://github.com/OpenD2K/opend2k). The recipe folder [recipes/ports/opend2k](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/opend2k) holds `build.sh`, which builds the source tarball from `recipe.json` (aarch64 in an Ubuntu 20.04 container for glibc compatibility, with clang 18 and a static libc++ for C++20). SDL3 is [bmdhacks/SDL `sdl2-backend`](https://github.com/bmdhacks/SDL/tree/sdl2-backend) at `6057d79`, an SDL3 that runs on the CFW's own SDL2, with `sdl3-sdl2-backend-fixes.patch` from the recipe folder. Its GPU API is off, so the game uses SDL's OpenGL ES 2 renderer (no 3D mode). The game, SDL3, `campaigns/` and `assets/` (without the option description clips) are bundled:

```sh
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DD2K_APP_NAME=OpenD2K -DD2K_SERVER=OFF \
  -DD2K_FETCH_SDL=ON -DFETCHCONTENT_SOURCE_DIR_SDL3=<shim> -DSDL_SDL2_BACKEND=ON -DSDL_GPU=OFF -DSDL_RENDER_GPU=OFF \
  -DSDL_X11=OFF -DSDL_WAYLAND=OFF -DSDL_KMSDRM=OFF -DSDL_VULKAN=OFF -DSDL_PIPEWIRE=OFF -DSDL_PULSEAUDIO=OFF \
  -DSDL_ALSA=OFF -DSDL_SNDIO=OFF -DSDL_OSS=OFF -DSDL_JACK=OFF -DSDL_UNIX_CONSOLE_BUILD=ON
cmake --build build --target d2k
cmake --install build --prefix stage
```
