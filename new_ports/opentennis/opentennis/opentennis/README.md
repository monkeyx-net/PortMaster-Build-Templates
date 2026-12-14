## Notes

Thanks to [FIZL0](https://github.com/FIZL0/opentennis) for OpenTennis, a from-scratch remaster of Hot Shots Tennis (PS2, 2007), and for the original PortMaster package this port is based on. Thanks to Clap Hanz and Sony Computer Entertainment for the original game.

No game data is included. You need a disc image (`.iso`, not `.chd`) made from your own copy, version 1.00, any region: Hot Shots Tennis (US, SCUS-97610), Everybody's Tennis (Europe, SCES-54535) or Minna no Tennis (Japan, SCPS-15113). Put it in `ports/opentennis/baseiso/` and start the port: the first start imports it once into `disc.pack`, after which the ISO can be deleted. Settings, mods and saves are kept in `ports/opentennis/`.

### Performance

This is a demanding game for handhelds. On 1 GB devices (RK3326, H700) it runs at about 12–15 fps; the first start sets the lowest graphics with a 30 fps limit (`settings-1gb.txt`). Don't lower Graphics → Mesh below 100% there: it keeps a second copy of the characters in memory, and with 1 GB a match then takes minutes to load. Delete `settings.txt` to get these defaults back. Before the game starts, a menu sets the frame rate (30 or 60 fps) and VSync and shows the controls; the other graphics options are in the game's own Settings. The game is limited by the CPU: where your system has a performance (maximum clock) setting, it helps by about 15% (RGB30: 24 to 28 fps).

With the European disc, the first match with each character takes a few minutes to start on these devices: its shot tables are converted for 60 Hz once and kept in `cache/traj60/`, so later matches start quickly.

## Controls

| Button | Action |
|--|--|
| B | Topspin |
| A | Slice |
| X | Lob |
| Start | Pause |
| Select | Rear camera |
| D-pad | Move |
| Left stick | Move |
| Right stick | Emotes (flick) |

Button names are as on Anbernic devices: B is the bottom face button, A the right one, X the top one. B or A serves. Select switches to the camera behind your player, and swaps the hand at character select. Buttons can be remapped in the game's settings.

## Compile

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from [FIZL0/opentennis](https://github.com/FIZL0/opentennis). The recipe folder [recipes/ports/opentennis](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/opentennis) holds `build.sh`, which keeps the launcher's `HST_PREWARM`/`HST_WEBGL2` in the release build, makes the game draw through KMS also where `/dev/fb0` exists (ArkOS and AmberELEC, whose GPU driver can't draw to it), builds wgpu's GL ES backend only, installs the Rust toolchain pinned by upstream and runs (aarch64 only):

```sh
cargo build --release --locked -p hst --no-default-features --features ship,hst-base/system-sdl2
```
