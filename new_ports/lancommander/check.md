# check_port: lancommander

`check_port.sh lancommander --fix --fix-license` on 2026-12-05 08:18, commit 7301a16.

**Result: ok, 9 warning(s)**

## Warnings

- libuuid.so.1 (aarch64) is needed by libs.aarch64/libfontconfig.so.1 but not bundled or in cfw_provided: check ldd on devices
- screenshot.png is a generated placeholder: replace it before submitting (test_port.sh --screenshot DEV)
- cover.png is a generated placeholder: replace it before submitting (test_port.sh --screenshot DEV)
- pmcheck port.json.exp (INFO): lancommander/port.json: exp is true: the port is hidden by default. Only for released ports that should stay hidden.
- pmcheck readme.missing-file (WARN): lancommander/README.md: The README refers to handoff.patch, which the package does not contain; nobody can repeat the build without it. Fix: Ship it (patches go in lancommander/patches/) or link where to get it.
- pmcheck bin.needed (INFO): 1 needed library not bundled and not on the known CFW list: libuuid.so.1 (lancommander/libs.aarch64/libfontconfig.so.1). Fix: Check on device; bundle a library only if a device reports it missing.
- pmcheck licenses.component (WARN): lancommander/libs.aarch64/libpsl-native.so: No licence found mentioning 'psl-native' (lancommander/libs.aarch64/libpsl-native.so). Fix: Add lancommander/licenses/LICENSE.psl-native.
- pmcheck sh.comments (INFO): LANCommander.sh:52: Multi-line comment block; keep comments to one short line per fix.
- pmcheck sh.template-diff (INFO): LANCommander.sh:31: Nothing below is an error. 7 lines differ from the template and the closest merged port, so reviewers will ask what each one is for. The ones PortMaster or the runtime already handle can go; the rest are fine with a one-line comment. Fix: Compare it with the 'OpenGL 2 (GLX) (GL4ES)' template (https://portmaster.games/contribute/porting/script-templates/) and with switchfin, the closest merged port: https://github.com/PortsMaster/PortMaster-New/blob/main/ports/switchfin/Switchfin.sh. Keep a block when a real device needs it, with a one-line comment saying which.

## Fixed by --fix

- LANCommander.sh:23: change "> file" to ": > file" (SC2188)
- set attr.min_glibc from "" to "2.29" (libs.aarch64/libe_sqlite3.so needs GLIBC_2.29)

## Fixed by --fix-license

- fetch licenses/LICENSE.fontconfig.txt for libs.aarch64/libfontconfig.so.1 from https://gitlab.freedesktop.org/fontconfig/fontconfig/-/raw/main/COPYING

## Notes

- aarch64 loads from libs.aarch64: libHarfBuzzSharp.so libSkiaSharp.so libe_sqlite3.so libfontconfig.so.1 libpsl-native.so
