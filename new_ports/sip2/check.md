# check_port: sip2

`check_port.sh sip2 --fix --fix-license` on 2027-01-01 12:32, commit eb452e6.

**Result: ok, 1 warning(s)**

## Warnings

- pmcheck sh.comments (INFO): Space Invaders Part 2.sh:26: Multi-line comment block; keep comments to one short line per fix.

## Fixed by --fix-license

- fetch licenses/LICENSE.libtheora.txt for libs.aarch64/libtheoradec.so.1 from https://raw.githubusercontent.com/xiph/theora/master/COPYING

## Notes

- aarch64 loads from libs.aarch64: libtheoradec.so.1
