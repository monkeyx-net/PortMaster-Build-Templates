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

Built with [PortMaster-Build-Templates](https://github.com/monkeyx-net/PortMaster-Build-Templates) from [FIZL0/opentennis](https://github.com/FIZL0/opentennis). The recipe folder [recipes/ports/opentennis](https://github.com/monkeyx-net/PortMaster-Build-Templates/tree/main/recipes/ports/opentennis) holds `build.sh`, which applies [`sdl2-pads.patch`](https://github.com/monkeyx-net/PortMaster-Build-Templates/blob/main/recipes/ports/opentennis/sdl2-pads.patch) (the game reads the pads through the system's SDL2 instead of a static SDL3), [`kms-display.patch`](https://github.com/monkeyx-net/PortMaster-Build-Templates/blob/main/recipes/ports/opentennis/kms-display.patch) (on systems with no display server whose GPU driver can't draw to `/dev/fb0`, such as ArkOS and AmberELEC, the game draws through KMS/GBM with DRM page flips) and [`mali-wayland.patch`](https://github.com/monkeyx-net/PortMaster-Build-Templates/blob/main/recipes/ports/opentennis/mali-wayland.patch) (the Mali driver works under a Wayland compositor such as ROCKNIX's sway) and [`audio-frames.patch`](https://github.com/monkeyx-net/PortMaster-Build-Templates/blob/main/recipes/ports/opentennis/audio-frames.patch) (the launcher sets the audio period: upstream's 11 ms one breaks ALSA on AmberELEC) and [`bind-groups.patch`](https://github.com/monkeyx-net/PortMaster-Build-Templates/blob/main/recipes/ports/opentennis/bind-groups.patch) (less GPU state rebuilt every frame on GL ES devices) and [`loading-screen.patch`](https://github.com/monkeyx-net/PortMaster-Build-Templates/blob/main/recipes/ports/opentennis/loading-screen.patch) (the loading screen comes down after 10 s at most on slow devices, not after 600 frames) and [`traj-cache.patch`](https://github.com/monkeyx-net/PortMaster-Build-Templates/blob/main/recipes/ports/opentennis/traj-cache.patch) (the European disc's shot tables, converted to 60 Hz, are kept in `cache/traj60/` instead of being rebuilt at every match start) and [`memory-log.patch`](https://github.com/monkeyx-net/PortMaster-Build-Templates/blob/main/recipes/ports/opentennis/memory-log.patch) (with `HST_FPS` set, the log shows the game's memory and the system's free memory while a match loads) and [`low-memory.patch`](https://github.com/monkeyx-net/PortMaster-Build-Templates/blob/main/recipes/ports/opentennis/low-memory.patch) (menu and result art drawn at 2x the disc's instead of 4x, and freed memory given back at each menu/match switch, so a match loads on 1 GB devices) and [`fewer-draws.patch`](https://github.com/monkeyx-net/PortMaster-Build-Templates/blob/main/recipes/ports/opentennis/fewer-draws.patch) (fewer draw calls a frame: hidden effects aren't drawn, and with Court Life off a third of the clouds) and [`post-filters.patch`](https://github.com/monkeyx-net/PortMaster-Build-Templates/blob/main/recipes/ports/opentennis/post-filters.patch) (the final composite skips the HUD's colour conversion where there is no HUD) and [`gl-program-cache.patch`](https://github.com/monkeyx-net/PortMaster-Build-Templates/blob/main/recipes/ports/opentennis/gl-program-cache.patch) (compiled shader programs are kept in `cache/gl/` and loaded on later runs, so only the first match after installing stops to compile them), installs the Rust toolchain pinned by upstream and runs (aarch64 only):

```sh
cargo build --release --locked -p hst --features ship
```
