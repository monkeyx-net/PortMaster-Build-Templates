# check_port: harmonist

`check_port.sh harmonist --test` on 2026-12-31 09:48, commit 9a6a2f348.

**Result: dry run, changes: 2 for --fix; 0 error(s) left, 2 warning(s)**

## Warnings

- pmcheck port.json.generator (INFO): harmonist/port.json: port.json differs from what the JSON generator writes: items_opt is null (generator: []); image is filled in (generator: null; PortMaster-New's build_release.py writes it from screenshot/cover files and replaces whatever is here). This shape comes from a built ports.json or an installed port. Fix: Make it with https://portmaster.games/tools/json-generator/.
- pmcheck images.cover-size (ERROR): harmonist/cover.png: cover is 387x241, must be 640x480. Fix: Make a 640x480 cover with https://portmaster.games/tools/cover-generator/

## To fix with --fix

- set Harmonist.sh to 644 (staged in git)
- letterbox cover.png from 387x241 to 640x480
