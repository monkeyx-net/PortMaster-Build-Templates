# check_port: endlesssky

`check_port.sh endlesssky --fix --fix-license` on 2026-12-10 18:17, commit ae12a5a.

**Result: ok, 2 warning(s)**

## Warnings

- pmcheck archive.read (WARN): endlesssky/assets6.tar.gz: endlesssky/assets6.tar.gz: could not read archive (truncated header).
- pmcheck sh.template-diff (INFO): Endless Sky.sh:27: Nothing below is an error. 6 lines differ from the template and the closest merged port, so reviewers will ask what each one is for. The ones PortMaster or the runtime already handle can go; the rest are fine with a one-line comment. Fix: Compare it with the 'Basic' template (https://portmaster.games/contribute/porting/script-templates/) and with lilt, the closest merged port: https://github.com/PortsMaster/PortMaster-New/blob/main/ports/lilt/LILT.sh. Keep a block when a real device needs it, with a one-line comment saying which.

## Notes

- endlesssky/assets6.tar.gz is a Git LFS pointer, ownership not checked
- aarch64 loads from libs.aarch64: libtheoradec.so.1
