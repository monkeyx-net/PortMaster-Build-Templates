# check_port: fulltiltpinball

`check_port.sh fulltiltpinball --fix --fix-license` on 2026-12-09 17:59, commit 979f4b5.

**Result: ok, 3 warning(s)**

## Warnings

- screenshot.png is a generated placeholder: replace it before submitting (test_port.sh --screenshot DEV)
- cover.png is a generated placeholder: replace it before submitting (test_port.sh --screenshot DEV)
- pmcheck port.json.store (INFO): fulltiltpinball/port.json: availability is "paid" but store is empty. The store page of a game that is sold goes in port.json's `store` list (278 of the 292 paid ports in the catalog have one), so players can find where to buy it. Fix: "store": [{"name": "Steam", "gameurl": "https://store.steampowered.com/app/\<id>/", "developerurl": "https://\<developer site>/"}]

## Fixed by --fix

- set attr.min_glibc from "" to "2.29" (SpaceCadetPinball.aarch64 needs GLIBC_2.29)
- add ## Compile section to README.md
