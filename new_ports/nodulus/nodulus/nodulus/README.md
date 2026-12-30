## Notes

Thanks to [Dan Kondratyuk](https://hyperparticle.com/) for creating Nodulus and releasing it under the MIT license, to Travis W. Hendrix and Stuart Myers for its music and sound, to Ethan "flibitijibibo" Lee and the FNA team, and to [JohnnyOnFlame](https://ko-fi.com/johnnyonflame) for bringing Mono and FNA to PortMaster.

The original is a Unity game. This port rebuilds it in C# on FNA so it runs on PortMaster's Mono runtime, with the original levels, music and sounds, and d-pad controls in place of touch swipes.

### How to install

Install the port via PortMaster. Everything the game needs is included.

Progress and settings live in `ports/nodulus/savedata`. Deleting `SavedLevels.yaml` there starts the levels afresh.

## Controls

| Button | Action |
|--|--|
|D-Pad/L-Stick|Select a cube on your island|
|Hold A + D-Pad|Move from the selected cube: pull up a rod, swing it, or push it into a gap|
|R-Stick|Move from the selected cube (flick)|
|Select|Restart level|
|Start|Pause menu|
|B|Level select|
|L1 / R1|Previous / next level|

The blue cubes are the island you can reach. Lift a rod by pulling it toward the selected cube, swing the standing rod round to another side, then push it down to bridge a gap to a cube. Reach the green cube to solve the level.

## Compile

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from [monkeyx-net/nodulus-fna](https://github.com/monkeyx-net/nodulus-fna). The recipe folder [recipes/ports/nodulus](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/nodulus) holds `build.sh`, which fetches FNA 24.06, zig 0.17.1 and the .NET 8 SDK, then runs:

```sh
tools/build_native.sh aarch64
tools/package.sh
```
