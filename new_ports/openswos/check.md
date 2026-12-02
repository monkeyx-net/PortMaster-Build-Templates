# check_port: openswos

`check_port.sh openswos --test` on 2026-12-02 10:07, commit 9abfc4c1f.

**Result: dry run, changes: none; 1 error(s) left, 1 warning(s)**

## Errors

- OpenSWOS.sh runs Love2D (love_11.5) but libs.aarch64/libtheoradec.so.1 is missing (AmberELEC lacks it): add it to FILES for aarch64 in build.sh and copy it from /usr/lib/aarch64-linux-gnu

## Warnings

- shellcheck new_ports/openswos/openswos/OpenSWOS.sh:39:14: warning: Don't use ls | grep. Use a glob or a for loop with a condition to allow non-alphanumeric filenames. [SC2010]
