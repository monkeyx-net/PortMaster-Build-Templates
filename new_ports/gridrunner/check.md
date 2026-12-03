# check_port: gridrunner

`check_port.sh gridrunner --fix --fix-license` on 2026-12-03 06:17, commit 221b91b.

**Result: ok, 0 warning(s)**

## Fixed by --fix

- set attr.min_glibc from "" to "2.29" (gridrunner.aarch64 needs GLIBC_2.29)
