# check_port: fulltiltpinball

`check_port.sh fulltiltpinball --test` on 2026-12-09 17:32, commit 4bdaabd53.

**Result: dry run, changes: 1 for --fix; 2 error(s) left, 4 warning(s)**

## Errors

- gameinfo.xml \<image> ./fulltiltpinball/cover.png does not exist
- no licenses/ folder

## Warnings

- no aarch64 binaries in new_ports/fulltiltpinball/fulltiltpinball/fulltiltpinball (not built yet?)
- README.md doesn't follow the template (## Notes / ## Controls / ## Compile): missing ## Compile. https://portmaster.games/tools/markdown-generator/ builds one
- no screenshot.png (make_images.sh creates a placeholder)
- no cover.png (make_images.sh creates a placeholder)

## To fix with --fix

- add ## Compile section to README.md

## Notes

- shellcheck not installed, launcher lint skipped
- pmcheck is not installed, skipped (pipx install git+https://github.com/PortsMaster/pmcheck)
