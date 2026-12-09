## Notes
Native port of GoldenEye 007 (N64) by [jkdansereau](https://github.com/jkdansereau/goldeneye-pc-port), built on the [n64decomp/007](https://github.com/n64decomp/007) decompilation and the Perfect Dark PC port's renderer.

Copy your US ROM (`.z64`, SHA-1 `abe01e4aeb033b6c0836819f549c791b26cfde83`) to `ports/goldeneye/data/` (or `ports/goldeneye/`). The launcher renames it to `ge007.ntsc-final.z64`. The first launch converts model and level data from it into `data/`, which takes a while on slower devices.

Settings, saves (`ge007.eep`) and `ge007.ini` are kept in `data/`. Press Select for the options menu.

## Controls

| Button | Action |
|--|--|
| Left Analog | Move / strafe |
| Right Analog | Aim / look |
| R2 | Fire |
| L2 / L1 | Aim mode |
| A | Use |
| X | Reload |
| Y | Change weapon |
| B | Watch / gadgets |
| L3 | Crouch |
| Start | Pause |
| Select | Options menu |

## Compile

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from [jkdansereau/goldeneye-pc-port](https://github.com/jkdansereau/goldeneye-pc-port). The recipe folder [recipes/ports/goldeneye](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/goldeneye) holds `build.sh`, which reads `recipe.json` and applies the patches and files in that folder before running the build command:

```sh
cmake -S . -B build-pc -DROMID=ntsc-final
```

`ge007-convert.<arch>` is upstream's ROM converter (`tools_pc/dist/prepare-assets/prepare-assets.py` and the `tools_pc/d43/d69/d88` emit scripts it runs), frozen with PyInstaller as in upstream's Linux release, so devices don't need Python.
