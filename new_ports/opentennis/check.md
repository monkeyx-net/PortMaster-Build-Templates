# check_port: opentennis

`check_port.sh opentennis --fix --fix-license` on 2026-12-07 19:55, commit 4f9f3a3.

**Result: ok, 1 warning(s)**

## Warnings

- pmcheck readme.missing-file (WARN): opentennis/README.md: The README refers to audio-frames.patch, bind-groups.patch, kms-display.patch, loading-screen.patch, memory-log.patch, sdl2-pads.patch, traj-cache.patch, which the package does not contain; nobody can repeat the build without it. Fix: Ship it (patches go in opentennis/patches/) or link where to get it.
