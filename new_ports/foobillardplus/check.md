# check_port: foobillardplus

`check_port.sh foobillardplus --fix --fix-license` on 2026-12-15 23:24, commit a0031c8.

**Result: ok, 1 warning(s)**

## Warnings

- pmcheck structure.too-many-files (WARN): 235 files in the package (limit 100). Pack the bulk data into a .tar.gz extracted on first launch. Largest folders by file count: data. Fix: Leave the binary, the library folder (libs.aarch64/, libs/), licenses/ and the control .ini outside the archive.

## Fixed by --fix

- set attr.min_glibc from "" to "2.29" (foobillardplus.aarch64 needs GLIBC_2.29)
- shrink screenshot.png from 323 to 86 kB (128 colours)
- shrink cover.png from 323 to 86 kB (128 colours)
