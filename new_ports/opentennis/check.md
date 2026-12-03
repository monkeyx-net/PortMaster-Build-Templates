# check_port: opentennis

`check_port.sh opentennis --fix --fix-license` on 2026-12-03 07:09, commit f86dda7.

**Result: ok, 1 warning(s)**

## Warnings

- pmcheck readme.missing-file (WARN): opentennis/README.md: The README refers to kms-display.patch, sdl2-pads.patch, which the package does not contain; nobody can repeat the build without it. Fix: Ship it (patches go in opentennis/patches/) or link where to get it.
