# check_port: lancommander

`check_port.sh lancommander --test` on 2026-12-05 07:58, commit 8396e63.

**Result: dry run, changes: 1 for --fix; 1 error(s) left, 8 warning(s)**

## Errors

- gameinfo.xml \<image> ./lancommander/cover.png does not exist

## Warnings

- build.sh FILES copies libSkiaSharp.so but no libs.\<arch>/ has it although aarch64 needs it: rebuild (or it is missing on the builder)
- build.sh FILES copies libHarfBuzzSharp.so but no libs.\<arch>/ has it although aarch64 needs it: rebuild (or it is missing on the builder)
- build.sh FILES copies libe_sqlite3.so but no libs.\<arch>/ has it although aarch64 needs it: rebuild (or it is missing on the builder)
- build.sh FILES copies libpsl-native.so but no libs.\<arch>/ has it although aarch64 needs it: rebuild (or it is missing on the builder)
- build.sh FILES copies libfontconfig.so.1 for aarch64 but nothing NEEDs it: drop it from FILES
- no aarch64 binaries in new_ports/lancommander/lancommander/lancommander (not built yet?)
- no screenshot.png (make_images.sh creates a placeholder)
- no cover.png (make_images.sh creates a placeholder)

## To fix with --fix

- LANCommander.sh:23: change "> file" to ": > file" (SC2188)

## Notes

- pmcheck is not installed, skipped (pipx install git+https://github.com/PortsMaster/pmcheck)
