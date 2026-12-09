## Notes

Thanks to [maxevans60](https://github.com/maxevans60/cm0102-bosman-edition) for the Bosman Edition, which recompiles the 2002 game into C with an SDL2 runtime, to Sports Interactive for Championship Manager 01/02, and to the CM 01/02 Update Team ([champman0102.co.uk](https://champman0102.co.uk)) for the season databases.

The game files are not included. Get a [Bosman Edition download](https://github.com/maxevans60/cm0102-bosman-edition/releases) of the same version as this port and copy its game folder to `ports/cm0102/game/`, so that `ports/cm0102/game/cm0102.exe` exists:

- Linux AppImage: run `./CM0102-Bosman-Edition-<version>-x86_64.AppImage --appimage-extract` and copy `squashfs-root/usr/share/game/`.
- Windows: copy the folder the installer made (with `cm0102.exe`, `Data`, `Seasons`).

The game starts in the classic 800x600 layout. Widescreen (1280x800) can be chosen in Bosman Edition Options, Display mode; it suits only large screens. Saves and `settings.txt` are in `ports/cm0102/saves/`.

## Controls

| Button | Action |
|--|--|
| D-pad / Left stick / Right stick | Move the pointer |
| A | Click |
| B | Right click |
| X | Continue Game |
| Y | Next unread news |
| L1 | Close a popup |
| R1 | Back |
| L2 (hold) | Slow pointer |
| R2 | Type text: Up/Down choose a letter, Right/A add it, Left/B delete, Start/R2 done, Select cancel |
| Start | Enter |

## Compile

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from [https://github.com/maxevans60/cm0102-bosman-edition/archive/refs/tags/v0.8.2.tar.gz](https://github.com/maxevans60/cm0102-bosman-edition/archive/refs/tags/v0.8.2.tar.gz). The recipe folder [recipes/ports/cm0102](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/cm0102) holds `build.sh`, which reads `recipe.json` and applies the patches and files in that folder before running the build command:

```sh
cmake --build build --target cm0102_recomp
```
