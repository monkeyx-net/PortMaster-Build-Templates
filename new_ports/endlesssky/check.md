# check_port: endlesssky

`check_port.sh endlesssky --fix` on 2026-12-09 13:21, commit 114a10054.

**Result: ok, 0 warning(s)**

## Fixed by --fix

- set attr.min_glibc from "" to "2.29" (endless-sky.aarch64 needs GLIBC_2.29)

## Notes

- shellcheck not installed, launcher lint skipped
- pmcheck is not installed, skipped (pipx install git+https://github.com/PortsMaster/pmcheck)
