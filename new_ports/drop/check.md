# check_port: drop

`check_port.sh drop --fix --fix-license` on 2026-12-05 17:55, commit ba590c9.

**Result: ok, 1 warning(s)**

## Warnings

- pmcheck port.json.exp (INFO): drop/port.json: exp is true: the port is hidden by default. Only for released ports that should stay hidden.

## Fixed by --fix

- set attr.min_glibc from "" to "2.30" (drop-pm.aarch64 needs GLIBC_2.30)

## Fixed by --fix-license

- fetch licenses/LICENSE.libtheora.txt for libs.aarch64/libtheoradec.so.1 from https://raw.githubusercontent.com/xiph/theora/master/COPYING

## Notes

- aarch64 loads from libs.aarch64: libtheoradec.so.1
