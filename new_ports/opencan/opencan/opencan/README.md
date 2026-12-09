## Notes

Thanks to [krazyjakee](https://github.com/krazyjakee/OpenCan) for OpenCan, an open source rebuild of Worms 2 (1997).

The game data is not included. Copy the folder of your own Worms 2 copy (the one with `Data` and `Weapons`; at least `Data/Gfx/Gfx.dir`, `Data/land.dat` and `Weapons/Worms.wep`) to `ports/opencan/worms2/`. The English GOG edition is the reference. If `frontend.exe` is there too, the original menu art is imported from it. Music plays from `worms2/music/TrackNN.ogg` when present.

Settings, teams, replays and progress are kept in `ports/opencan/conf/`.

## Controls

| Button | Action |
|--|--|
| D-Pad / Left Analog | Move, walk and aim |
| A | Select / forward jump |
| B | Back / vertical jump |
| X | Context action |
| Y | Skip turn / start battle |
| L1/R1 | Previous / next weapon |
| L2 | Fuse or animal count |
| R2 | Charge and fire (hold, release) |
| Right Analog | Mouse |
| R3 | Left click (choose a map target) |
| L3 | Right click (weapon menu) |
| Start | Pause |

## Compile

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from [krazyjakee/OpenCan](https://github.com/krazyjakee/OpenCan). The recipe folder [recipes/ports/opencan](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/opencan) holds `build.sh`, which reads `recipe.json` and applies the patches and files in that folder before running the build command:

```sh
cargo build --release --locked -p w2-client
```
