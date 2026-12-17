# check_port: endlesssky

`check_port.sh endlesssky --fix --fix-license` on 2026-12-17 07:15, commit 46b1b2e.

**Result: ok, 1 warning(s)**

## Warnings

- pmcheck port.json.generator (INFO): endlesssky/port.json: port.json differs from what the JSON generator writes: image is filled in (generator: null; PortMaster-New's build_release.py writes it from screenshot/cover files and replaces whatever is here). This shape comes from a built ports.json or an installed port. Fix: Make it with https://portmaster.games/tools/json-generator/.

## Notes

- aarch64 loads from libs.aarch64: libtheoradec.so.1
