# check_port: endlesssky

`check_port.sh endlesssky --fix --fix-license` on 2026-12-16 23:59, commit e901222.

**Result: ok, 2 warning(s)**

## Warnings

- pmcheck port.json.generator (INFO): endlesssky/port.json: port.json differs from what the JSON generator writes: items_opt is null (generator: []); image is filled in (generator: null; PortMaster-New's build_release.py writes it from screenshot/cover files and replaces whatever is here). This shape comes from a built ports.json or an installed port. Fix: Make it with https://portmaster.games/tools/json-generator/.
- pmcheck images.screenshot-copy (WARN): endlesssky/screenshot.png: screenshot.png is the same file as cover.png. The screenshot shows the game running, captured on a device (4:3, 640x480); a copy of the cover tells players nothing about how it plays. Fix: Capture the game on a device and save it as screenshot.png.

## Notes

- aarch64 loads from libs.aarch64: libtheoradec.so.1
