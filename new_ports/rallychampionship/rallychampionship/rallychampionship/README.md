## Notes

Rally Championship Remaster by novocast reimplements Mobil 1 Rally
Championship (1999, Magnetic Fields): https://github.com/novocast/rally-championship-remaster

Nothing from the original game is included. Copy these from your own copy of
the PC game into `ports/rallychampionship/game/` (about 600 MB):

- `RAL.EXE`
- the `files` folder
- the `var` folder (it also holds your saves, so copying an existing `var`
  carries your progress across)

The game renders at 800x600 and is scaled to the screen. Screens that are not
4:3 show black bars at the sides.

The code is licensed PolyForm Noncommercial 1.0.0 and the replacement art in
`overrides/` CC BY-NC 4.0.

## Controls

| Button | Action |
|--|--|
| D-pad / Left stick | Menus: move. Race: steer |
| R2 / L2 | Throttle / Brake |
| A | Menus: select. Race: handbrake |
| B | Menus: back. Race: gear up (manual gearbox) |
| X | Gear down (manual gearbox) |
| Y | Next camera view |
| L1 (hold) | Reset car |
| Start | Menus: select. Race: pause |
| Select | Menus: back. Race: retire |
| Select + Start | Quit |

Buttons are by position (Xbox layout): A is the bottom face button.

## Compile

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from [novocast/rally-championship-remaster](https://github.com/novocast/rally-championship-remaster). The recipe folder [recipes/ports/rallychampionship](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/rallychampionship) holds `build.sh`, which reads `recipe.json` and applies the patches and files in that folder before running the build command:

```sh
cmake --build build --target rally
```
