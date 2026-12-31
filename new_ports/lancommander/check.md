# check_port: lancommander

`check_port.sh lancommander --fix --fix-license` on 2026-12-31 09:35, commit 9a6a2f3.

**Result: ok, 4 warning(s)**

## Warnings

- pmcheck port.json.exp (INFO): lancommander/port.json: exp is true: the port is hidden by default. Only for released ports that should stay hidden.
- pmcheck gameinfo.releasedate (INFO): lancommander/gameinfo.xml: \<releasedate> 20261126T000000 is within the last few weeks. It is the game's own first release date, not the day the port was made. Fix: Use the date the game first came out (Wikipedia, the store page or the project's first release).
- pmcheck images.screenshot-copy (WARN): lancommander/screenshot.png: screenshot.png is the same file as cover.png. The screenshot shows the game running, captured on a device (4:3, 640x480); a copy of the cover tells players nothing about how it plays. Fix: Capture the game on a device and save it as screenshot.png.
- pmcheck sh.template-diff (INFO): LANCommander.sh:32: 9 lines differ from the template and sneggpit, the closest merged port. None of them is an error; below is what each block does, grouped by what to do with it. Fix: Delete what is listed under 'Never runs' and 'Can go', change what is under 'Needs a fix', and keep the rest; a comment doesn't make a block that never runs needed. Give each block you keep without a note a one-line comment above it saying what it does. Compare it with the 'Basic' template (https://portmaster.games/contribute/porting/script-templates/) and with sneggpit: https://github.com/PortsMaster/PortMaster-New/blob/main/ports/sneggpit/Sneggpit.sh.

## Notes

- aarch64 loads from libs.aarch64: libtheoradec.so.1
