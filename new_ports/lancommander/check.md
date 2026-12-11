# check_port: lancommander

`check_port.sh lancommander --fix --fix-license` on 2026-12-11 15:40, commit db7d556.

**Result: ok, 3 warning(s)**

## Warnings

- pmcheck port.json.exp (INFO): lancommander/port.json: exp is true: the port is hidden by default. Only for released ports that should stay hidden.
- pmcheck gameinfo.releasedate (INFO): lancommander/gameinfo.xml: \<releasedate> 20261126T000000 is within the last few weeks. It is the game's own first release date, not the day the port was made. Fix: Use the date the game first came out (Wikipedia, the store page or the project's first release).
- pmcheck sh.template-diff (INFO): LANCommander.sh:32: 9 lines differ from the template and sneggpit, the closest merged port. None of them is an error; below is what each block does, grouped by what to do with it. Fix: Compare it with the 'Basic' template (https://portmaster.games/contribute/porting/script-templates/) and with sneggpit: https://github.com/PortsMaster/PortMaster-New/blob/main/ports/sneggpit/Sneggpit.sh. Keep a block when a real device needs it, with a one-line comment saying which.

## Notes

- aarch64 loads from libs.aarch64: libtheoradec.so.1
