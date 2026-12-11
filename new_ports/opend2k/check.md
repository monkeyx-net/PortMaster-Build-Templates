# check_port: opend2k

`check_port.sh opend2k --fix --fix-license` on 2026-12-11 12:53, commit 8d8377a.

**Result: ok, 4 warning(s)**

## Warnings

- pmcheck structure.too-many-files (WARN): 335 files in the package (limit 100). Pack the bulk data into a .tar.gz extracted on first launch. Largest folders by file count: campaigns, assets. Fix: Leave the binary, the library folder (libs.aarch64/, libs/), licenses/ and the control .ini outside the archive.
- pmcheck port.json.generator (INFO): opend2k/port.json: port.json differs from what the JSON generator writes: items_opt is null (generator: []); image is filled in (generator: null; PortMaster-New's build_release.py writes it from screenshot/cover files and replaces whatever is here). This shape comes from a built ports.json or an installed port. Fix: Make it with https://portmaster.games/tools/json-generator/.
- pmcheck readme.missing-file (WARN): opend2k/README.md: The README refers to sdl3-sdl2-backend-fixes.patch, which the package does not contain; nobody can repeat the build without it. Fix: Ship it (patches go in opend2k/patches/) or link where to get it.
- pmcheck sh.env-knobs (WARN): OpenD2K.sh:51: Override switches read from the environment that nothing sets: MOUSE_SCALE. Players start ports from the menu, where these can't be set, so they look like switches from testing. Fix: Keep the one path the port uses and drop the switches.

## Fixed by --fix

- set attr.min_glibc from "" to "2.30" (d2k.aarch64 needs GLIBC_2.30)

## Notes

- aarch64 loads from libs.aarch64: libSDL3.so.0 libtheoradec.so.1
- x86_64 loads from libs.x86_64: libSDL3.so.0
