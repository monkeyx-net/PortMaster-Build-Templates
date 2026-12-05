# check_port: lancommander

`check_port.sh lancommander --test` on 2026-12-05 07:42, commit 61d2429.

**Result: dry run, changes: none; 1 error(s) left, 6 warning(s)**

## Errors

- gameinfo.xml \<image> ./lancommander/cover.png does not exist

## Warnings

- build.sh FILES copies libSkiaSharp.so but no libs.\<arch>/ has it although aarch64 needs it: rebuild (or it is missing on the builder)
- build.sh FILES copies libHarfBuzzSharp.so but no libs.\<arch>/ has it although aarch64 needs it: rebuild (or it is missing on the builder)
- build.sh FILES copies libe_sqlite3.so but no libs.\<arch>/ has it although aarch64 needs it: rebuild (or it is missing on the builder)
- no aarch64 binaries in new_ports/lancommander/lancommander/lancommander (not built yet?)
- no screenshot.png (make_images.sh creates a placeholder)
- no cover.png (make_images.sh creates a placeholder)

## Notes

- shellcheck not installed, launcher lint skipped
- pmcheck is not installed, skipped (pipx install git+https://github.com/PortsMaster/pmcheck)
