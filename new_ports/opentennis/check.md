# check_port: opentennis

`check_port.sh opentennis --fix --fix-license` on 2026-12-08 09:04, commit 6308d5a.

**Result: ok, 1 warning(s)**

## Warnings

- pmcheck readme.missing-file (WARN): opentennis/README.md: The README refers to audio-frames.patch, bind-groups.patch, fewer-draws.patch, kms-display.patch, loading-screen.patch, low-memory.patch, mali-wayland.patch, memory-log.patch, sdl2-pads.patch, traj-cache.patch, which the package does not contain; nobody can repeat the build without it. Fix: Ship it (patches go in opentennis/patches/) or link where to get it.

## Notes

- aarch64 loads from libs.aarch64: libtheoradec.so.1
