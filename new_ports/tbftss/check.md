# check_port: tbftss

`check_port.sh tbftss --test` on 2026-12-05 07:31, commit a201470.

**Result: dry run, changes: 1 for --fix; 2 error(s) left, 5 warning(s)**

## Errors

- The Battle for the Solar System.sh runs Love2D (love_11.5) but libs.aarch64/libtheoradec.so.1 is missing (AmberELEC lacks it): add it to FILES for aarch64 in build.sh and copy it from /usr/lib/aarch64-linux-gnu
- gameinfo.xml \<image> ./tbftss/cover.png does not exist

## Warnings

- build.sh FILES copies libtheoradec.so.1 but no libs.\<arch>/ has it although aarch64 needs it: rebuild (or it is missing on the builder)
- no aarch64 binaries in new_ports/tbftss/tbftss/tbftss (not built yet?)
- README.md doesn't follow the template (## Notes / ## Controls / ## Compile): missing ## Compile. https://portmaster.games/tools/markdown-generator/ builds one
- no screenshot.png (make_images.sh creates a placeholder)
- no cover.png (make_images.sh creates a placeholder)

## To fix with --fix

- add ## Compile section to README.md

## Notes

- shellcheck not installed, launcher lint skipped
- pmcheck is not installed, skipped (pipx install git+https://github.com/PortsMaster/pmcheck)
