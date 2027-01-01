# check_port: sip2

`check_port.sh sip2 --fix --fix-license` on 2027-01-01 12:12, commit 09f8703.

**Result: ok, 1 warning(s)**

## Warnings

- pmcheck structure.too-many-files (WARN): 351 files in the package (limit 100). Pack the bulk data into a .tar.gz extracted on first launch. Largest folders by file count: assets. Fix: Leave the binary, the library folder (libs.aarch64/, libs/), licenses/ and the control .ini outside the archive.

## Fixed by --fix

- port.json: items_opt null -> [], attr.image -> null (as the JSON generator writes them)
- set Space Invaders Part 2.sh to 644 (staged in git)
