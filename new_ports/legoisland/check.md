# check_port: legoisland

`check_port.sh legoisland --fix --fix-license` on 2026-12-07 19:55, commit 4f9f3a3.

**Result: ok, 6 warning(s)**

## Warnings

- screenshot.png is a generated placeholder: replace it before submitting (test_port.sh --screenshot DEV)
- cover.png is a generated placeholder: replace it before submitting (test_port.sh --screenshot DEV)
- pmcheck readme.missing-file (WARN): legoisland/README.md: The README refers to sdl3-sdl2-backend-fixes.patch, which the package does not contain; nobody can repeat the build without it. Fix: Ship it (patches go in legoisland/patches/) or link where to get it.
- pmcheck port.json.store (INFO): legoisland/port.json: availability is "paid" but store is empty. The store page of a game that is sold goes in port.json's `store` list (278 of the 292 paid ports in the catalog have one), so players can find where to buy it. Fix: "store": [{"name": "Steam", "gameurl": "https://store.steampowered.com/app/\<id>/", "developerurl": "https://\<developer site>/"}]
- pmcheck licenses.component (WARN): legoisland/libs.aarch64/liblego1.so: No licence found mentioning 'lego1' (legoisland/libs.aarch64/liblego1.so). Fix: Add legoisland/licenses/LICENSE.lego1.
- pmcheck sh.comments (INFO): LEGO Island.sh:44: Multi-line comment block; keep comments to one short line per fix.

## Fixed by --fix

- README.md sections: ## Information, ## Installation, ## Launcher, ## Controls, ## Thanks, ## Compile -> ## Notes, ## Controls, ## Compile

## Notes

- aarch64 loads from libs.aarch64: libSDL3.so.0 liblego1.so libtheoradec.so.1
- x86_64 loads from libs.x86_64: libSDL3.so.0 liblego1.so
