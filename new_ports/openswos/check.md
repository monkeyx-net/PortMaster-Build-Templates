# check_port: openswos

`check_port.sh openswos` on 2026-12-02 10:02, commit 7f425f9c5.

**Result: ok, 1 warning(s)**

## Warnings

- shellcheck new_ports/openswos/openswos/OpenSWOS.sh:39:14: warning: Don't use ls | grep. Use a glob or a for loop with a condition to allow non-alphanumeric filenames. [SC2010]
