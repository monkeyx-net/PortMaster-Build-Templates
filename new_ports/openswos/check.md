# check_port: openswos

`check_port.sh openswos --fix --fix-license` on 2026-12-02 10:17, commit 3406f01.

**Result: ok, 1 warning(s)**

## Warnings

- shellcheck new_ports/openswos/openswos/OpenSWOS.sh:39:14: warning: Don't use ls | grep. Use a glob or a for loop with a condition to allow non-alphanumeric filenames. [SC2010]

## Notes

- aarch64 loads from libs.aarch64: libtheoradec.so.1
