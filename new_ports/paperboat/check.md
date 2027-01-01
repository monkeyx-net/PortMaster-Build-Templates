# check_port: paperboat

`check_port.sh paperboat --fix --fix-license` on 2027-01-01 11:58, commit 8ac83a7.

**Result: ok, 8 warning(s)**

## Warnings

- libzstd.so.1 (x86_64) is needed by libs.x86_64/libzip.so.5 but not bundled or in cfw_provided: check ldd on devices
- libcrypto.so.3 (x86_64) is needed by libs.x86_64/libzip.so.5 but not bundled or in cfw_provided: check ldd on devices
- pmcheck libs.common (WARN): paperboat/libs.aarch64/libbz2.so.1: libbz2.so.1 (in paperboat/libs.aarch64) are near-universal on CFW images; bundling them only bloats the port. Fix: Remove them and test on device; add back only what a device reports missing.
- pmcheck port.json.store (INFO): paperboat/port.json: availability is "paid" but store is empty. The store page of a game that is sold goes in port.json's `store` list (278 of the 292 paid ports in the catalog have one), so players can find where to buy it. Fix: "store": [{"name": "Steam", "gameurl": "https://store.steampowered.com/app/\<id>/", "developerurl": "https://\<developer site>/"}]
- pmcheck sh.template-diff (INFO): PaperBoat.sh:35: 6 lines differ from the template. None of them is an error; below is what each block does, grouped by what to do with it. Fix: Delete what is listed under 'Never runs' and 'Can go', change what is under 'Needs a fix', and keep the rest; a comment doesn't make a block that never runs needed. Give each block you keep without a note a one-line comment above it saying what it does. Compare it with the 'Basic' template (https://portmaster.games/contribute/porting/script-templates/).
- pmcheck port.rom-source (WARN): paperboat/port.json: The port asks for ROM files (`paperboat/port.json`: ".z64") but doesn't say where they legitimately come from. The hard rules: the player brings their own copy, and the instructions name one legitimate source; for cartridge games that is a dump of the player's own cartridge. No ROM sites, not even by hint. Fix: Say in port.json's inst, the README and the data folder's instruction file that the ROMs are dumps of the player's own cartridges.
- pmcheck legal.upstream (WARN): README.md: The port builds on https://github.com/HarbourMasters/PaperBoat: its `README.md` says "* [The Paper Mario decomp team](https://github.com/pmret/papermario)"; the repository is 300 days old. The hard rules take only vetted decompilations (public for years, known authors, never taken down), on Multiverse only, and no AI-made or unvetted ones; a reimplementation that takes its game logic from a decompilation counts as one. The crew decides. Fix: Say in the PR where the code comes from and how long the project has been public; the crew decides main, MV or neither.
- pmcheck legal.decomp (INFO): README.md: README.md mentions a decompilation ("decompilation"). PortMaster takes only vetted decomps: public for years, known authors, never taken down, built from the decomp team's own code with their OK and credit. They go to multiverse (PortMaster-MV-New). New, unvetted or AI-generated decomps aren't accepted. The crew checks this one. Fix: Link the decomp project in the README and credit its team.

## Fixed by --fix

- port.json: items_opt null -> [], attr.image -> null (as the JSON generator writes them)

## Notes

- aarch64 loads from libs.aarch64: libbz2.so.1 libcrypto.so.1.1 liblzma.so.5 libtheoradec.so.1 libtinyxml2.so.10 libzip.so.5
- x86_64 loads from libs.x86_64: libbz2.so.1.0 liblzma.so.5 libtinyxml2.so.10 libzip.so.5
