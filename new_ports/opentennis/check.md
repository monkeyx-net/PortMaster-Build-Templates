# check_port: opentennis

`check_port.sh opentennis` on 2026-12-07 20:40, commit 3c43f5bf0.

**Result: 1 error(s), 1 warning(s)**

## Errors

- OpenTennis.sh runs Love2D (love_11.5) but libs.aarch64/libtheoradec.so.1 is missing (AmberELEC lacks it): add it to FILES for aarch64 in build.sh and copy it from /usr/lib/aarch64-linux-gnu

## Warnings

- pmcheck readme.missing-file (WARN): opentennis/README.md: The README refers to audio-frames.patch, bind-groups.patch, kms-display.patch, loading-screen.patch, low-memory.patch, memory-log.patch, sdl2-pads.patch, traj-cache.patch, which the package does not contain; nobody can repeat the build without it. Fix: Ship it (patches go in opentennis/patches/) or link where to get it.
