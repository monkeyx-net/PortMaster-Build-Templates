# check_port: lancommander

`check_port.sh lancommander --test` on 2026-12-11 15:31, commit fa46ff8b0.

**Result: dry run, changes: none; 0 error(s) left, 2 warning(s)**

## Warnings

- pmcheck port.json.exp (INFO): lancommander/port.json: exp is true: the port is hidden by default. Only for released ports that should stay hidden.
- pmcheck sh.template-diff (INFO): LANCommander.sh:32: Nothing below is an error. 9 lines differ from the template and the closest merged port, so reviewers will ask what each one is for. The ones PortMaster or the runtime already handle can go; the rest are fine with a one-line comment. Fix: Compare it with the 'Basic' template (https://portmaster.games/contribute/porting/script-templates/) and with sneggpit, the closest merged port: https://github.com/PortsMaster/PortMaster-New/blob/main/ports/sneggpit/Sneggpit.sh. Keep a block when a real device needs it, with a one-line comment saying which.

## Notes

- aarch64 loads from libs.aarch64: libtheoradec.so.1
