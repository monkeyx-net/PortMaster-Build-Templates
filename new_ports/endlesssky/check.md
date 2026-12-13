# check_port: endlesssky

`check_port.sh endlesssky --fix --fix-license` on 2026-12-13 13:26, commit a533b63.

**Result: ok, 2 warning(s)**

## Warnings

- pmcheck port.json.generator (INFO): endlesssky/port.json: port.json differs from what the JSON generator writes: items_opt is null (generator: []); image is filled in (generator: null; PortMaster-New's build_release.py writes it from screenshot/cover files and replaces whatever is here). This shape comes from a built ports.json or an installed port. Fix: Make it with https://portmaster.games/tools/json-generator/.
- pmcheck gameinfo.releasedate (INFO): endlesssky/gameinfo.xml: \<releasedate> 20261031T000000 is within the last few weeks. It is the game's own first release date, not the day the port was made. Fix: Use the date the game first came out (Wikipedia, the store page or the project's first release).

## Notes

- aarch64 loads from libs.aarch64: libtheoradec.so.1
