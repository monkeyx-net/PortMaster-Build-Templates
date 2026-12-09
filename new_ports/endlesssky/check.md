# check_port: endlesssky

`check_port.sh endlesssky --fix --fix-license` on 2026-12-09 14:09, commit 886c97a.

**Result: ok, 1 warning(s)**

## Warnings

- pmcheck structure.too-many-files (WARN): 7414 files in the package (limit 100). Pack the bulk data into a .tar.gz extracted on first launch. Largest folders by file count: images, sounds, data. Fix: Leave the binary, the library folder (libs.aarch64/, libs/), licenses/ and the control .ini outside the archive.

## Fixed by --fix

- Endless Sky.sh:22: change "> file" to ": > file" (SC2188)
