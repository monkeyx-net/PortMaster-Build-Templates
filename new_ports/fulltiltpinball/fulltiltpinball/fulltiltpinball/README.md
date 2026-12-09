## Notes

Thanks to [Excelsies](https://github.com/Excelsies/FullTiltPinball-Native) for Dragon's Keep and Skulduggery, and to [Andrey Muzychenko](https://github.com/k4zmu2a/SpaceCadetPinball) for the SpaceCadetPinball decompilation it builds on.

Requires your own copy of Full Tilt! Pinball. Copy these folders from the CD into `ports/fulltiltpinball/`, keeping the upper-case names:

| Table | Folder | Files |
|---|---|---|
| Space Cadet | `CADET/` | `CADET.DAT`, `SOUND/` |
| Dragon's Keep | `DRAGON/` | `DRAGON.DAT`, `DRAGON.EXE`, `SOUND/` |
| Skulduggery | `PIRATES/` | `PIRATES.DAT`, `PIRATES.EXE`, `SOUND/` |

Dragon's Keep and Skulduggery read their text from the `.EXE`, so it must sit next to the `.DAT`.

Choose the table in the menu bar under Options > Table: L2 shows the menu bar, X opens it, the D-pad and A select. Music is off by default (Options > Audio).

## Controls

| Button | Action |
|--|--|
| L1 | Left flipper |
| R1 | Right flipper |
| A | Plunger |
| D-pad left/right/up | Nudge the table |
| Start | Pause |
| Y | New game |
| L2 | Show/hide the menu bar |
| X | Open the menu bar |
| Select | Quit |

## Compile

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from [Excelsies/FullTiltPinball-Native](https://github.com/Excelsies/FullTiltPinball-Native). The recipe folder [recipes/ports/fulltiltpinball](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/fulltiltpinball) holds `build.sh`, which reads `recipe.json` and applies the patches and files in that folder before running the build command:

```sh
cmake --build build -j
```
