# check_port: soh

`check_port.sh soh --fix --fix-license` on 2026-12-30 11:32, commit ac6108d.

**Result: ok, 9 warning(s)**

## Warnings

- libzstd.so.1 (x86_64) is needed by libs.x86_64/libzip.so.5 but not bundled or in cfw_provided: check ldd on devices
- libcrypto.so.3 (x86_64) is needed by libs.x86_64/libzip.so.5 but not bundled or in cfw_provided: check ldd on devices
- libbz2.so.1 (x86_64) is needed by soh.elf.x86_64 but not bundled or in cfw_provided: check ldd on devices
- pmcheck libs.common (WARN): soh/libs.aarch64/libbz2.so.1: libbz2.so.1 (in soh/libs.aarch64) are near-universal on CFW images; bundling them only bloats the port. Fix: Remove them and test on device; add back only what a device reports missing.
- pmcheck port.json.store (INFO): soh/port.json: availability is "paid" but store is empty. The store page of a game that is sold goes in port.json's `store` list (278 of the 292 paid ports in the catalog have one), so players can find where to buy it. Fix: "store": [{"name": "Steam", "gameurl": "https://store.steampowered.com/app/\<id>/", "developerurl": "https://\<developer site>/"}]
- pmcheck sh.template-diff (INFO): Ship of Harkinian.sh:32: 7 lines differ from the template. None of them is an error; below is what each block does, grouped by what to do with it. Fix: Delete what is listed under 'Never runs' and 'Can go', change what is under 'Needs a fix', and keep the rest; a comment doesn't make a block that never runs needed. Give each block you keep without a note a one-line comment above it saying what it does. Compare it with the 'Basic' template (https://portmaster.games/contribute/porting/script-templates/).
- pmcheck port.rom-source (WARN): soh/README.md: The port asks for ROM files (`soh/README.md`: "roms") but doesn't say where they legitimately come from. The hard rules: the player brings their own copy, and the instructions name one legitimate source; for cartridge games that is a dump of the player's own cartridge. No ROM sites, not even by hint. Fix: Say in port.json's inst, the README and the data folder's instruction file that the ROMs are dumps of the player's own cartridges.
- pmcheck legal.upstream (WARN): README.md: The port builds on https://github.com/HarbourMasters/Shipwright: its `README.md` says "Ship of Harkinian (SOH) is built atop a custom library dubbed libultraship (LUS). Back in the N64 days, there was an SDK distributed to developers named libultr"; the repository is 4 years old; it has AI-assistant files (`AGENTS.md`). The hard rules take only vetted decompilations (public for years, known authors, never taken down), on Multiverse only, and no AI-made or unvetted ones; a reimplementation that takes its game logic from a decompilation counts as one. The crew decides. Fix: Say in the PR where the code comes from and how long the project has been public; the crew decides main, MV or neither.
- pmcheck legal.decomp (INFO): README.md: README.md mentions a decompilation ("decompiled"). PortMaster takes only vetted decomps: public for years, known authors, never taken down, built from the decomp team's own code with their OK and credit. They go to multiverse (PortMaster-MV-New). New, unvetted or AI-generated decomps aren't accepted. The crew checks this one. Fix: Link the decomp project in the README and credit its team.

## Notes

- aarch64 loads from libs.aarch64: libSDL2_net-2.0.so.0 libbz2.so.1 libcrypto.so.1.1 liblzma.so.5 libogg.so.0 libopus.so.0 libopusfile.so.0 libtheoradec.so.1 libzip.so.5
- x86_64 loads from libs.x86_64: libSDL2_net-2.0.so.0 libbz2.so.1.0 liblzma.so.5 libogg.so.0 libopus.so.0 libopusfile.so.0 libzip.so.5
