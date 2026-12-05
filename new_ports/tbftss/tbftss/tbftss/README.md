## Notes

The Battle for the Solar System: The Pandoran War, a 2D mission-based space shooter by Stephen J Sweeney / Parallel Realities.

The game data is extracted on first launch. The game reads the gamepad itself; menus use an on-screen pointer moved with the left stick and clicked with R2. Button bindings can be changed in Options > Controls. Saves and settings are kept in `conf/`.

Thanks to [Stephen J Sweeney](https://github.com/stephenjsweeney/tbftss) for creating this game. Code is GPL-2.0; graphics and data are CC BY-NC-SA 3.0 (see `licenses/`).

## Controls

| Button | Action |
|--|--|
| Left Analog | Steer / move pointer |
| R2 | Fire / click |
| L2 | Select target |
| A | Accelerate |
| B | Boost / back |
| X | ECM |
| Y | Brake |
| L1 | Fire missile |
| R1 | Switch guns |
| Dpad Up | Radar |
| Dpad Left/Right | Previous / next fighter |
| Start | Pause |

## Compile

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from [stephenjsweeney/tbftss](https://github.com/stephenjsweeney/tbftss). The recipe folder [recipes/ports/tbftss](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/tbftss) holds `build.sh`, which reads `recipe.json` and applies the patches and files in that folder before running the build command:

```sh
make DATA_DIR=. tbftss
```
