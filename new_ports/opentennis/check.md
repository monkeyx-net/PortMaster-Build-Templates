# check_port: opentennis

`check_port.sh opentennis --fix` on 2026-12-03 03:16, commit 0cc578c.

**Result: ok, 1 warning(s)**

## Warnings

- no aarch64 binaries in new_ports/opentennis/opentennis/opentennis (not built yet?)

## Fixed by --fix

- shrink screenshot.png from 99 to 96 kB (256 colours)
- shrink cover.png from 99 to 96 kB (256 colours)

## Notes

- shellcheck not installed, launcher lint skipped
- pmcheck is not installed, skipped (pipx install git+https://github.com/PortsMaster/pmcheck)
