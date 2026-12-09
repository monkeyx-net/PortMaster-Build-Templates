# check_port: cm0102

`check_port.sh cm0102 --test` on 2026-12-09 18:18, commit 0b3b0607c.

**Result: dry run, changes: 1 for --fix; 2 error(s) left, 4 warning(s)**

## Errors

- gameinfo.xml \<image> ./cm0102/cover.png does not exist
- licenses/ is empty

## Warnings

- no aarch64 binaries in new_ports/cm0102/cm0102/cm0102 (not built yet?)
- README.md doesn't follow the template (## Notes / ## Controls / ## Compile): missing ## Compile. https://portmaster.games/tools/markdown-generator/ builds one
- no screenshot.png (make_images.sh creates a placeholder)
- no cover.png (make_images.sh creates a placeholder)

## To fix with --fix

- add ## Compile section to README.md

## Notes

- shellcheck not installed, launcher lint skipped
- pmcheck is not installed, skipped (pipx install git+https://github.com/PortsMaster/pmcheck)
