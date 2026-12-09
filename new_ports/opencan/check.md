# check_port: opencan

`check_port.sh opencan --fix --fix-license` on 2026-12-09 14:09, commit 886c97a.

**Result: ok, 2 warning(s)**

## Warnings

- screenshot.png is a generated placeholder: replace it before submitting (test_port.sh --screenshot DEV)
- cover.png is a generated placeholder: replace it before submitting (test_port.sh --screenshot DEV)

## Fixed by --fix

- set attr.min_glibc from "" to "2.30" (opencan.aarch64 needs GLIBC_2.30)
- add ## Compile section to README.md
