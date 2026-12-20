# check_port: soh

`check_port.sh soh --fix --fix-license` on 2026-12-20 20:15, commit 41df3a4.

**Result: ok, 8 warning(s)**

## Warnings

- libzstd.so.1 (x86_64) is needed by libs.x86_64/libzip.so.5 but not bundled or in cfw_provided: check ldd on devices
- libcrypto.so.3 (x86_64) is needed by libs.x86_64/libzip.so.5 but not bundled or in cfw_provided: check ldd on devices
- libbz2.so.1 (x86_64) is needed by soh.elf.x86_64 but not bundled or in cfw_provided: check ldd on devices
- pmcheck port.json.generator (INFO): soh/port.json: port.json differs from what the JSON generator writes: items_opt is null (generator: []); image is filled in (generator: null; PortMaster-New's build_release.py writes it from screenshot/cover files and replaces whatever is here). This shape comes from a built ports.json or an installed port. Fix: Make it with https://portmaster.games/tools/json-generator/.
- pmcheck libs.common (WARN): soh/libs.aarch64/libbz2.so.1: libbz2.so.1 (in soh/libs.aarch64) are near-universal on CFW images; bundling them only bloats the port. Fix: Remove them and test on device; add back only what a device reports missing.
- pmcheck port.json.availability (WARN): soh/port.json: availability is "free", but the player has to supply their own copy of a game (README.md: "your own roms"). A game the player has to own is not free: PortMaster lists these ports as "paid". Fix: "availability": "paid"
- pmcheck sh.template-diff (INFO): Ship of Harkinian.sh:32: 7 lines differ from the template. None of them is an error; below is what each block does, grouped by what to do with it. Fix: Delete what is listed under 'Never runs' and 'Can go', change what is under 'Needs a fix', and keep the rest; a comment doesn't make a block that never runs needed. Give each block you keep without a note a one-line comment above it saying what it does. Compare it with the 'Basic' template (https://portmaster.games/contribute/porting/script-templates/).
- pmcheck port.rom-source (WARN): soh/README.md: The port asks for ROM files (`soh/README.md`: "roms") but doesn't say where they legitimately come from. The hard rules: the player brings their own copy, and the instructions name one legitimate source; for cartridge games that is a dump of the player's own cartridge. No ROM sites, not even by hint. Fix: Say in port.json's inst, the README and the data folder's instruction file that the ROMs are dumps of the player's own cartridges.

## Notes

- aarch64 loads from libs.aarch64: libSDL2_net-2.0.so.0 libbz2.so.1 libcrypto.so.1.1 liblzma.so.5 libogg.so.0 libopus.so.0 libopusfile.so.0 libtheoradec.so.1 libzip.so.5
- x86_64 loads from libs.x86_64: libSDL2_net-2.0.so.0 libbz2.so.1.0 liblzma.so.5 libogg.so.0 libopus.so.0 libopusfile.so.0 libzip.so.5
