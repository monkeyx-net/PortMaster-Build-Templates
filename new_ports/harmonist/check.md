# check_port: harmonist

`check_port.sh harmonist --fix --fix-license` on 2026-12-31 09:58, commit 9aff580.

**Result: ok, 1 warning(s)**

## Warnings

- pmcheck port.json.generator (INFO): harmonist/port.json: port.json differs from what the JSON generator writes: items_opt is null (generator: []); image is filled in (generator: null; PortMaster-New's build_release.py writes it from screenshot/cover files and replaces whatever is here). This shape comes from a built ports.json or an installed port. Fix: Make it with https://portmaster.games/tools/json-generator/.

## Fixed by --fix

- letterbox cover.png from 387x241 to 640x480
- shrink cover.png from 172 to 66 kB (256 colours)
