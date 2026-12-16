# check_port: opentennis

`check_port.sh opentennis --fix` on 2026-12-16 19:47, commit 4af70c425.

**Result: ok, 1 warning(s)**

## Warnings

- pmcheck port.json.store (INFO): opentennis/port.json: availability is "paid" but store is empty. The store page of a game that is sold goes in port.json's `store` list (278 of the 292 paid ports in the catalog have one), so players can find where to buy it. Fix: "store": [{"name": "Steam", "gameurl": "https://store.steampowered.com/app/\<id>/", "developerurl": "https://\<developer site>/"}]

## Notes

- shellcheck not installed, launcher lint skipped
- aarch64 loads from libs.aarch64: libtheoradec.so.1
