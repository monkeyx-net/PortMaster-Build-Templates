# check_port: opencan

`check_port.sh opencan --test` on 2026-12-09 13:44, commit ac5a7a776.

**Result: dry run, changes: 1 for --fix; 1 error(s) left, 4 warning(s)**

## Errors

- gameinfo.xml \<image> ./opencan/cover.png does not exist

## Warnings

- no aarch64 binaries in new_ports/opencan/opencan/opencan (not built yet?)
- README.md doesn't follow the template (## Notes / ## Controls / ## Compile): missing ## Compile. https://portmaster.games/tools/markdown-generator/ builds one
- no screenshot.png (make_images.sh creates a placeholder)
- no cover.png (make_images.sh creates a placeholder)

## To fix with --fix

- add ## Compile section to README.md

## Notes

- shellcheck not installed, launcher lint skipped
- pmcheck is not installed, skipped (pipx install git+https://github.com/PortsMaster/pmcheck)
