# check_port: lancommander

`check_port.sh lancommander --test` on 2026-12-05 10:32, commit fd9021e.

**Result: dry run, changes: none; 1 error(s) left, 4 warning(s)**

## Errors

- LANCommander.sh runs Love2D (love_11.5) but libs.aarch64/libtheoradec.so.1 is missing (AmberELEC lacks it): add it to FILES for aarch64 in build.sh and copy it from /usr/lib/aarch64-linux-gnu

## Warnings

- build.sh FILES copies libtheoradec.so.1 but no libs.\<arch>/ has it although aarch64 needs it: rebuild (or it is missing on the builder)
- no aarch64 binaries in new_ports/lancommander/lancommander/lancommander (not built yet?)
- pmcheck port.json.exp (INFO): lancommander/port.json: exp is true: the port is hidden by default. Only for released ports that should stay hidden.
- pmcheck sh.template-diff (INFO): LANCommander.sh:32: Nothing below is an error. 8 lines differ from the template and the closest merged port, so reviewers will ask what each one is for. The ones PortMaster or the runtime already handle can go; the rest are fine with a one-line comment. Fix: Compare it with the 'Basic' template (https://portmaster.games/contribute/porting/script-templates/) and with sneggpit, the closest merged port: https://github.com/PortsMaster/PortMaster-New/blob/main/ports/sneggpit/Sneggpit.sh. Keep a block when a real device needs it, with a one-line comment saying which.
