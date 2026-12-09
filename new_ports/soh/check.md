# check_port: soh

`check_port.sh soh --fix --fix-license` on 2026-12-09 20:05, commit f3ffe9f.

**Result: ok, 9 warning(s)**

## Warnings

- Ship of Harkinian.sh sets a trap: make sure pm_finish still runs
- libzstd.so.1 (x86_64) is needed by libs.x86_64/libzip.so.5 but not bundled or in cfw_provided: check ldd on devices
- libcrypto.so.3 (x86_64) is needed by libs.x86_64/libzip.so.5 but not bundled or in cfw_provided: check ldd on devices
- libbz2.so.1 (x86_64) is needed by soh.elf.x86_64 but not bundled or in cfw_provided: check ldd on devices
- pmcheck readme.layout (INFO): soh/README.md: README doesn't follow the template: it uses HTML (\<img>, \<p>). Fix: ## Notes / ## Controls / ## Compile in plain markdown; https://portmaster.games/tools/markdown-generator/ builds one.
- pmcheck libs.common (WARN): soh/libs.aarch64/libbz2.so.1: libbz2.so.1 (in soh/libs.aarch64) are near-universal on CFW images; bundling them only bloats the port. Fix: Remove them and test on device; add back only what a device reports missing.
- pmcheck port.json.store (INFO): soh/port.json: availability is "paid" but store is empty. The store page of a game that is sold goes in port.json's `store` list (278 of the 292 paid ports in the catalog have one), so players can find where to buy it. Fix: "store": [{"name": "Steam", "gameurl": "https://store.steampowered.com/app/\<id>/", "developerurl": "https://\<developer site>/"}]
- pmcheck sh.template-diff (INFO): Ship of Harkinian.sh:32: Nothing below is an error. 10 lines differ from the template and the closest merged port, so reviewers will ask what each one is for. The ones PortMaster or the runtime already handle can go; the rest are fine with a one-line comment. Fix: Compare it with the 'Basic' template (https://portmaster.games/contribute/porting/script-templates/). Keep a block when a real device needs it, with a one-line comment saying which.
- pmcheck sh.swap (INFO): soh/swap.txt:43: The port sets up swap or zram on the device. It also writes a swapfile with dd/fallocate: check where it lands (never outside the port folder) and that it is removed. Reviewers ask whether it's needed, and whether every exit path turns it off again. Fix: Keep it only for a measured out-of-memory problem; prefer zram, and switch it off on exit.

## Fixed by --fix

- letterbox cover.png from 400x300 to 640x480
- shrink cover.png from 329 to 79 kB (64 colours)

## Notes

- aarch64 loads from libs.aarch64: libSDL2_net-2.0.so.0 libbz2.so.1 libcrypto.so.1.1 liblzma.so.5 libogg.so.0 libopus.so.0 libopusfile.so.0 libtheoradec.so.1 libzip.so.5
- x86_64 loads from libs.x86_64: libSDL2_net-2.0.so.0 libbz2.so.1.0 liblzma.so.5 libogg.so.0 libopus.so.0 libopusfile.so.0 libzip.so.5
