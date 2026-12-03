# check_port: opentennis

`check_port.sh opentennis --fix --fix-license` on 2026-12-03 06:11, commit 17334ee.

**Result: ok, 1 warning(s)**

## Warnings

- pmcheck readme.missing-file (WARN): opentennis/README.md: The README refers to sdl2-pads.patch, which the package does not contain; nobody can repeat the build without it. Fix: Ship it (patches go in opentennis/patches/) or link where to get it.

## Fixed by --fix

- set attr.min_glibc from "" to "2.30" (opentennis.aarch64 needs GLIBC_2.30)
