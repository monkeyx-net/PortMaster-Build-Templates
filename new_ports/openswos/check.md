# check_port: openswos

`check_port.sh openswos --fix --fix-license` on 2026-12-02 08:58, commit 0047742.

**Result: ok, 2 warning(s)**

## Warnings

- shellcheck new_ports/openswos/openswos/OpenSWOS.sh:37:14: warning: Don't use ls | grep. Use a glob or a for loop with a condition to allow non-alphanumeric filenames. [SC2010]
- build.sh FILES copies libtheoradec.so.1 but no libs.\<arch>/ has it although aarch64 needs it: rebuild (or it is missing on the builder)
