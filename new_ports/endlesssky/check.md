# check_port: endlesssky

`check_port.sh endlesssky --test` on 2026-12-10 11:57, commit 2b8b83c4c.

**Result: dry run, changes: none; 1 error(s) left, 0 warning(s)**

## Errors

- Endless Sky.sh runs Love2D (love_11.5) but libs.aarch64/libtheoradec.so.1 is missing (AmberELEC lacks it): add it to FILES for aarch64 in build.sh and copy it from /usr/lib/aarch64-linux-gnu
