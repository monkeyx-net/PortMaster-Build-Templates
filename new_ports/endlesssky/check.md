# check_port: endlesssky

`check_port.sh endlesssky --test` on 2026-12-10 14:18, commit cf4d4c33d.

**Result: dry run, changes: none; 0 error(s) left, 1 warning(s)**

## Warnings

- pmcheck sh.template-diff (INFO): Endless Sky.sh:27: Nothing below is an error. 7 lines differ from the template and the closest merged port, so reviewers will ask what each one is for. The ones PortMaster or the runtime already handle can go; the rest are fine with a one-line comment. Fix: Compare it with the 'Basic' template (https://portmaster.games/contribute/porting/script-templates/) and with lilt, the closest merged port: https://github.com/PortsMaster/PortMaster-New/blob/main/ports/lilt/LILT.sh. Keep a block when a real device needs it, with a one-line comment saying which.

## Notes

- aarch64 loads from libs.aarch64: libtheoradec.so.1
