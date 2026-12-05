# check_port: tbftss

`check_port.sh tbftss --fix --fix-license` on 2026-12-05 08:20, commit 4f85e35.

**Result: ok, 0 warning(s)**

## Fixed by --fix

- set attr.min_glibc from "" to "2.29" (tbftss.aarch64 needs GLIBC_2.29)
- add ## Compile section to README.md
- shrink screenshot.png from 221 to 95 kB (128 colours)
- shrink cover.png from 221 to 95 kB (128 colours)

## Notes

- aarch64 loads from libs.aarch64: libtheoradec.so.1
